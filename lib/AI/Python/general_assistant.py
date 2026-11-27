"""General questions outside the app ("what's the latest news", "who won the
match", "weather tomorrow") and places ("where is Central Park",
"directions to the nearest gas station").

Python port of GeneralAssitant.dart. Standard library only.

 * Places open Google Maps in the default web browser.
 * Everything else is answered by Claude with live web search, as a short
   spoken reply.

Configure ONE of these with environment variables:
  AI_PROXY_URL=https://your-server/ai/ask   (and optional AI_PROXY_TOKEN)
  ANTHROPIC_API_KEY=sk-ant-...              (testing only)

Use the proxy for real builds: a key shipped inside an app can be pulled
out. The proxy just adds the key and forwards the JSON body to
https://api.anthropic.com/v1/messages, returning the response unchanged.
"""

from __future__ import annotations

import json
import logging
import os
import re
import socket
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Any, Dict, List, Optional

log = logging.getLogger(__name__)


@dataclass(frozen=True)
class MapIntent:
    place: str  # place to search for; empty -> just open Maps
    directions: bool = False  # True -> turn-by-turn directions

    def __str__(self) -> str:
        return f"{'directions' if self.directions else 'search'}: {self.place}"


@dataclass(frozen=True)
class GeneralReply:
    text: str  # text to speak
    map: Optional[MapIntent] = None  # set when the user wants to see a place


# ---------------- Places -> Google Maps ----------------

_FILLER = re.compile(
    r"\b(?:please|kindly|hey quincy|quincy|can you|could you|would you|"
    r"will you|i want to|i wanna|i need to|i'd like to|for me)\b",
    re.I,
)

_DIRECTION_PATTERNS = [
    re.compile(
        r"^(?:navigate|directions?|route|drive|take me|get me|guide me|"
        r"how (?:do|can|should) i (?:get|go)|how to (?:get|go|reach)|"
        r"show (?:me )?(?:the )?(?:way|route|directions?)|"
        r"give me directions?|get directions?)\s+(?:me\s+)?"
        r"(?:to|for|towards|till)\s+(.+)$"
    ),
    re.compile(r"^(?:go|drive|walk)\s+to\s+(.+)$"),
    re.compile(r"^how far is\s+(.+)$"),
]

_SEARCH_PATTERNS = [
    re.compile(
        r"^(?:open|show|launch)\s+(?:the\s+)?(?:google\s+)?maps?\s+"
        r"(?:of|for|to|at|with)\s+(.+)$"
    ),
    re.compile(
        r"^(?:show|find|search|locate|look up|search for|show me)\s+(.+?)"
        r"\s+(?:on|in)\s+(?:the\s+)?(?:google\s+)?maps?$"
    ),
    re.compile(
        r"^(?:where is|where's|wheres|where are|where can i find|"
        r"show me where|location of|address of|what is the address of|"
        r"what's the address of|locate)\s+(.+)$"
    ),
    re.compile(
        r"^(?:find|show|search for|look for)\s+(?:me\s+)?(?:a\s+|an\s+|some\s+)?"
        r"(.+?\s+(?:near|around|close to)\s+(?:me|here|by|us)(?:\s.*)?)$"
    ),
    re.compile(r"^(.+?\s+near\s+(?:me|here|by|us))$"),
]

_NEAREST = re.compile(
    r"^(?:where is |where are |where's |find |show |show me |what is |"
    r"what's |whats |take me to |navigate to |directions to )?(?:the\s+)?"
    r"(?:nearest|closest|nearby)\s+(.+)$"
)

_OPEN_MAPS_ONLY = re.compile(r"^(?:open|show|launch)\s+(?:the\s+)?(?:google\s+)?maps?$")

# ---------------- General questions ----------------

_QUESTION_START = re.compile(
    r"^(?:what|what's|whats|who|who's|whos|when|why|how|which|is|are|was|"
    r"were|do|does|did|can|could|should|will|would|tell me|explain|define|"
    r"give me|search|look up|google|find out|latest|today|news|weather|"
    r"translate|calculate|convert|i want to know|any news|what's new)\b",
    re.I,
)

_GENERAL_TOPIC = re.compile(
    r"\b(?:news|headlines?|weather|temperature|forecast|rain|score|match|"
    r"game|stock|price|rate|exchange|election|president|prime minister|"
    r"capital|population|meaning|definition|recipe|history|holiday|time in|"
    r"traffic|flight|movie|song|who won|latest|today|tomorrow|yesterday)\b",
    re.I,
)

_MAP_LINE = re.compile(r"^\s*(MAP|DIRECTIONS)\s*:\s*(.+?)\s*$", re.M | re.I)

_API_URL = "https://api.anthropic.com/v1/messages"


class GeneralAssistant:
    def __init__(
        self,
        proxy_url: Optional[str] = None,
        proxy_token: Optional[str] = None,
        api_key: Optional[str] = None,
        model: str = "claude-sonnet-5-5",
        country: Optional[str] = None,  # two letters, e.g. 'US'
        region: Optional[str] = None,
        city: Optional[str] = None,
        timezone: Optional[str] = None,  # IANA, e.g. 'America/Chicago'
    ) -> None:
        self.proxy_url = proxy_url if proxy_url is not None else os.environ.get("AI_PROXY_URL", "")
        self.proxy_token = (
            proxy_token if proxy_token is not None else os.environ.get("AI_PROXY_TOKEN", "")
        )
        self.api_key = api_key if api_key is not None else os.environ.get("ANTHROPIC_API_KEY", "")
        self.model = model
        self.country = country
        self.region = region
        self.city = city
        self.timezone = timezone

        # Short memory so follow-ups work ("and what about tomorrow?").
        self._history: List[Dict[str, Any]] = []
        self._last_ask = datetime.fromtimestamp(0)

    @property
    def is_configured(self) -> bool:
        return bool(self.proxy_url or self.api_key)

    def clear_history(self) -> None:
        self._history.clear()

    # ---------------- Places ----------------

    @staticmethod
    def detect_map_intent(text: str) -> Optional[MapIntent]:
        """"where is Central Park" -> search, "directions to the airport" ->
        directions, "nearest gas station" -> "gas station near me"."""
        t = _FILLER.sub(" ", text.lower())
        t = re.sub(r"[?!.,]+", " ", t)
        t = re.sub(r"\s+", " ", t).strip()
        if not t:
            return None

        if _OPEN_MAPS_ONLY.match(t):
            return MapIntent("")

        nearest = _NEAREST.match(t)
        if nearest:
            what = _clean_place(nearest.group(1))
            if what:
                directions = bool(re.match(r"^(?:take me|navigate|directions?)", t))
                return MapIntent(f"{what} near me", directions=directions)

        for p in _DIRECTION_PATTERNS:
            m = p.match(t)
            if m:
                place = _clean_place(m.group(1))
                if place:
                    return MapIntent(place, directions=True)
        for p in _SEARCH_PATTERNS:
            m = p.match(t)
            if m:
                place = _clean_place(m.group(1))
                if place:
                    return MapIntent(place)
        return None

    @staticmethod
    def map_url(m: MapIntent) -> str:
        if not m.place:
            return "https://www.google.com/maps"
        if m.directions:
            q = urllib.parse.urlencode({"api": "1", "destination": m.place})
            return f"https://www.google.com/maps/dir/?{q}"
        q = urllib.parse.urlencode({"api": "1", "query": m.place})
        return f"https://www.google.com/maps/search/?{q}"

    @staticmethod
    def open_map(m: MapIntent) -> bool:
        """Opens Google Maps. Returns False if nothing could open the link."""
        try:
            return webbrowser.open(GeneralAssistant.map_url(m))
        except Exception as e:  # noqa: BLE001
            log.warning("Could not open maps: %s", e)
            return False

    # ---------------- General questions ----------------

    @staticmethod
    def looks_like_general_question(text: str) -> bool:
        """A question or a request for information (not an app command)."""
        t = _FILLER.sub(" ", text.lower()).strip()
        if t.endswith("?"):
            return True
        return bool(_QUESTION_START.match(t) or _GENERAL_TOPIC.search(t))

    def _system_prompt(self) -> str:
        date = datetime.now().strftime("%Y-%m-%d")
        return (
            "You are Quincy, the voice assistant inside an inspection app. "
            "The user is speaking to you, and your reply is read aloud by "
            f"text-to-speech. Today is {date}.\n"
            "Answer any question: news, weather, sports, places, general "
            "knowledge, maths, definitions and so on. Use web search for "
            "anything current or that may have changed, and give the most "
            "recent facts you find.\n"
            "Reply in two to four short sentences of plain spoken English. No "
            "markdown, lists, headings, links, URLs, emojis or citation marks. "
            "Say numbers and dates the way a person would say them.\n"
            "If you are not sure, say so briefly instead of guessing.\n"
            "If the user wants to see, find or go to a place, add one last line "
            'exactly like "MAP: place name, city" (or "DIRECTIONS: place name, '
            'city" for directions). Do not mention this line in your answer.'
        )

    def ask(self, question: str) -> GeneralReply:
        if not self.is_configured:
            return GeneralReply(
                "I can't answer general questions yet, because the AI service is "
                "not set up in this app."
            )

        # Forget the old conversation after a long pause
        if datetime.now() - self._last_ask > timedelta(minutes=10):
            self._history.clear()
        self._last_ask = datetime.now()

        self._history.append({"role": "user", "content": question})
        while len(self._history) > 10:
            del self._history[0:2]  # drop the oldest question + answer

        try:
            raw = self._call_claude()
            if not raw.strip():
                self._history.pop()
                return GeneralReply(
                    "Sorry, I couldn't find an answer to that. Try asking another way."
                )
            self._history.append({"role": "assistant", "content": raw})
            return self._to_reply(raw)
        except (TimeoutError, socket.timeout):
            self._history.pop()
            return GeneralReply("That took too long. Please check your internet and ask again.")
        except urllib.error.HTTPError as e:
            log.warning("General assistant error: %s", e)
            self._history.pop()
            return GeneralReply("Sorry, I couldn't get an answer right now. Please try again.")
        except urllib.error.URLError as e:
            self._history.pop()
            if isinstance(e.reason, (TimeoutError, socket.timeout)):
                return GeneralReply(
                    "That took too long. Please check your internet and ask again."
                )
            return GeneralReply("I'm offline right now, so I can't look that up.")
        except Exception as e:  # noqa: BLE001
            log.warning("General assistant error: %s", e)
            self._history.pop()
            return GeneralReply("Sorry, I couldn't get an answer right now. Please try again.")

    def _call_claude(self) -> str:
        messages = list(self._history)
        texts: List[str] = []

        tool: Dict[str, Any] = {"type": "web_search_20250305", "name": "web_search", "max_uses": 3}
        if self.country or self.city or self.timezone:
            loc: Dict[str, Any] = {"type": "approximate"}
            if self.city:
                loc["city"] = self.city
            if self.region:
                loc["region"] = self.region
            if self.country:
                loc["country"] = self.country
            if self.timezone:
                loc["timezone"] = self.timezone
            tool["user_location"] = loc

        use_proxy = bool(self.proxy_url)
        url = self.proxy_url if use_proxy else _API_URL
        headers = {"content-type": "application/json"}
        if use_proxy and self.proxy_token:
            headers["authorization"] = f"Bearer {self.proxy_token}"
        if not use_proxy:
            headers["x-api-key"] = self.api_key
            headers["anthropic-version"] = "2023-06-01"

        # A long web search may pause; send the turn back to let it finish.
        for _ in range(3):
            body = {
                "model": self.model,
                "max_tokens": 700,
                "system": self._system_prompt(),
                "messages": messages,
                "tools": [tool],
            }
            req = urllib.request.Request(
                url, data=json.dumps(body).encode("utf-8"), headers=headers, method="POST"
            )
            with urllib.request.urlopen(req, timeout=40) as res:
                status = res.status
                payload = res.read().decode("utf-8")
            if status != 200:
                raise RuntimeError(f"AI service {status}: {payload}")

            data = json.loads(payload)
            content = data.get("content") or []
            for block in content:
                if isinstance(block, dict) and block.get("type") == "text":
                    texts.append(str(block.get("text") or ""))

            if data.get("stop_reason") != "pause_turn":
                break
            messages.append({"role": "assistant", "content": content})
        return "".join(texts)

    def _to_reply(self, raw: str) -> GeneralReply:
        mp: Optional[MapIntent] = None
        m = _MAP_LINE.search(raw)
        if m:
            mp = MapIntent(m.group(2).strip(), directions=m.group(1).upper() == "DIRECTIONS")
        spoken = _for_speech(_MAP_LINE.sub(" ", raw))
        if not spoken and mp is not None:
            spoken = f"Opening {mp.place} in Maps."
        return GeneralReply(spoken, map=mp)


def _clean_place(s: str) -> str:
    t = s.strip()
    t = re.sub(r"^(?:the|a|an)\s+", "", t, count=1)
    t = re.sub(r"\s+(?:on|in)\s+(?:the\s+)?(?:google\s+)?maps?$", "", t, count=1)
    t = re.sub(r"\s+(?:located|situated)$", "", t, count=1)
    return t.strip()


def _for_speech(s: str) -> str:
    """Removes anything that sounds bad when read aloud."""
    t = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)
    t = re.sub(r"https?://\S+", "", t)
    t = re.sub(r"^\s*#+\s*", "", t, flags=re.M)
    t = re.sub(r"^\s*(?:[-*•]|\d+[.)])\s+", "", t, flags=re.M)
    t = re.sub(r"[*_`#>]", "", t)
    t = re.sub(r"\s+", " ", t).strip()

    # Keep it short for speech: cut at a sentence end near 600 characters
    if len(t) > 600:
        cut = -1
        for m in re.finditer(r"[.!?]\s", t):
            if m.start() > 600:
                break
            cut = m.start()
        t = t[: cut + 1] if cut > 200 else t[:600] + "…"
    return t


if __name__ == "__main__":
    import sys

    q = " ".join(sys.argv[1:]) or "what's the weather tomorrow?"
    intent = GeneralAssistant.detect_map_intent(q)
    if intent is not None:
        print("Map:", intent, "->", GeneralAssistant.map_url(intent))
    else:
        print(GeneralAssistant().ask(q).text)
