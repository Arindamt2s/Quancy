"""AI Guide conversation: "submit my inspection" - Python port of
SubmitFlowReply.dart (VoiceSubmitFlow).

  User: "Submit my inspection"
  AI:   "Which inspection do you want to submit? Mobile Food?"
  User: "Mobile Food"
  AI:   "Which business?"
  User: "Mobile Test 200"
  (one incomplete inspection)  -> submits it
  (more than one)              -> "Mobile Test 200 has 2 incomplete
                                   inspections: 1, October 13 at 10:46 AM;
                                   2, October 20 at 12:20 PM.
                                   Which date and time?"
  User: "October 20 at 12:20"  (or "the second one")
  AI:   "Submitting Mobile Test 200 from October 20 at 12:20 PM."
        -> reply.inspection_id is set; the app opens it and submits it.

Steps are skipped when the user already said them:
  "submit mobile food Mobile Test 200 October 13 at 10:46 AM"

Incomplete inspections are read from the MobileFoodInspection table of a
sqlite3 database (pass a connection), or from your own loader function.
"""

from __future__ import annotations

import logging
import re
import sqlite3
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from enum import Enum, auto
from typing import Callable, Dict, List, Mapping, Optional, Sequence

log = logging.getLogger(__name__)


# ---------------------------------------------------------------------------
# Result
# ---------------------------------------------------------------------------


@dataclass
class SubmitFlowReply:
    text: str  # what the AI says
    keep_listening: bool = True  # keep the microphone open for the answer
    inspection_id: Optional[str] = None  # set when the inspection is chosen


# ---------------------------------------------------------------------------
# One incomplete inspection (row of MobileFoodInspection)
# ---------------------------------------------------------------------------

_MONTHS = [
    "January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December",
]
_MONTH_SHORT = [
    "jan", "feb", "mar", "apr", "may", "jun",
    "jul", "aug", "sep", "oct", "nov", "dec",
]


def _parse_date(v: object) -> Optional[datetime]:
    s = str(v or "").strip()
    if not s:
        return None
    try:
        return datetime.fromisoformat(s.replace("Z", "+00:00"))
    except ValueError:
        try:
            return datetime.fromisoformat(s[:10])
        except ValueError:
            return None


def _hm(v: object):
    parts = str(v if v is not None else "").split(":")
    if len(parts) < 2:
        return None, None

    def to_int(x: str) -> Optional[int]:
        x = x.strip()
        return int(x) if x.lstrip("-").isdigit() else None

    return to_int(parts[0]), to_int(parts[1])


@dataclass
class IncompleteInspectionRef:
    inspection_id: str
    business_name: str
    permit_number: str
    date: Optional[datetime] = None
    hour_in: Optional[int] = None
    minute_in: Optional[int] = None
    hour_out: Optional[int] = None
    minute_out: Optional[int] = None

    @classmethod
    def from_row(cls, r: Mapping[str, object]) -> "IncompleteInspectionRef":
        hi, mi = _hm(r.get("time_in"))
        ho, mo = _hm(r.get("time_out"))
        return cls(
            inspection_id=str(r.get("inspection_id")),
            business_name=str(r.get("business_name") or ""),
            permit_number=str(r.get("permit_number") or ""),
            date=_parse_date(r.get("inspection_date")),
            hour_in=hi,
            minute_in=mi,
            hour_out=ho,
            minute_out=mo,
        )

    @property
    def spoken_date(self) -> str:
        """"October 13"."""
        if self.date is None:
            return "no date"
        return f"{_MONTHS[self.date.month - 1]} {self.date.day}"

    @property
    def spoken_time(self) -> str:
        """"10:46 AM"."""
        if self.hour_in is None or self.minute_in is None:
            return ""
        h12 = 12 if self.hour_in % 12 == 0 else self.hour_in % 12
        ap = "AM" if self.hour_in < 12 else "PM"
        return f"{h12}:{self.minute_in:02d} {ap}"

    @property
    def spoken_when(self) -> str:
        """"October 13 at 10:46 AM"."""
        t = self.spoken_time
        return self.spoken_date if not t else f"{self.spoken_date} at {t}"


# ---------------------------------------------------------------------------
# Conversation
# ---------------------------------------------------------------------------


class _Stage(Enum):
    IDLE = auto()
    ASK_TYPE = auto()
    ASK_BUSINESS = auto()
    ASK_WHICH = auto()


# ---- Phrases ----
_SUBMIT_INTENT = re.compile(r"\b(submit|upload|send in|send off)\b")
_CANCEL = re.compile(r"\b(cancel|never ?mind|forget it|stop|no thanks|not now)\b")
_OTHER_COMMAND = re.compile(r"\b(open|logout|log out|help|close|show)\b")
_MOBILE_FOOD = re.compile(r"\bmobile\b|\bfood truck")
_OTHER_TYPE = re.compile(
    r"\b(restaurant|tobacco|nursing|pool|complaint|temporary|retail|"
    r"food inspection|food establishment)\b"
)
_YES = re.compile(r"\b(yes|yeah|yep|sure|ok|okay|correct|right|that one)\b")

# Words that are never part of a business name.
_STOP = {
    "submit", "upload", "send", "in", "off", "my", "the", "a", "an",
    "inspection", "inspections", "for", "of", "please", "mobile", "food",
    "truck", "business", "name", "is", "it", "on", "at", "to", "and",
    "called", "incomplete", "yes", "okay", "ok", "that", "this", "from",
    "am", "pm", "today", "yesterday", "number", "option", "first", "second",
    "third", "fourth", "fifth", "last", "latest", "oldest", "can", "you",
    "i", "want", "would", "like", "one", "with", "date", "time", "hey",
    "quincy", "now", "just", "go", "ahead", "which", "st", "nd", "rd", "th",
}

# ---- Date / time ----
_TIME_COLON = re.compile(r"\b(\d{1,2}):(\d{2})\s*(a ?m|p ?m)?\b")
_TIME_AM_PM = re.compile(r"\b(\d{1,2})(?: (\d{2}))?\s*(a ?m|p ?m)\b")
_TIME_AT = re.compile(r"\bat (\d{1,2})(?: (\d{2}))?\b")
_DATE_NUMERIC = re.compile(r"\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b")
_DATE_ISO = re.compile(r"\b(\d{4}) (\d{1,2}) (\d{1,2})\b")
_DAY_NUMBER = re.compile(r"\b(\d{1,2})(?:st|nd|rd|th)?\b")


class VoiceSubmitFlow:
    def __init__(
        self,
        user_id: Callable[[], Optional[int]],
        db: Optional[sqlite3.Connection] = None,
        loader: Optional[Callable[[Optional[int]], List[IncompleteInspectionRef]]] = None,
    ) -> None:
        """Pass either a sqlite3 ``db`` connection (reads MobileFoodInspection)
        or a ``loader(user_id) -> [IncompleteInspectionRef]`` function."""
        if db is None and loader is None:
            raise ValueError("Pass db or loader")
        self.user_id = user_id
        self._db = db
        self._loader = loader
        self._stage = _Stage.IDLE
        self._all: List[IncompleteInspectionRef] = []
        self._choices: List[IncompleteInspectionRef] = []

    @property
    def is_active(self) -> bool:
        """True while the AI is waiting for an answer of this conversation."""
        return self._stage != _Stage.IDLE

    def reset(self) -> None:
        self._stage = _Stage.IDLE
        self._all = []
        self._choices = []

    # ---------------- Entry point ----------------

    def handle(self, raw: str) -> Optional[SubmitFlowReply]:
        """Returns a reply when this conversation handles [raw], or None to
        let the other voice commands handle it."""
        t = _norm(raw)
        if not t:
            return None

        # ---- Start: "submit my inspection" ----
        if not self.is_active:
            if not _SUBMIT_INTENT.search(t):
                return None
            try:
                self._all = self._load_incomplete()
            except Exception as e:  # noqa: BLE001
                log.error("Voice submit: load incomplete error: %s", e)
                self.reset()
                return SubmitFlowReply(
                    "Sorry, I couldn't read your saved inspections.", keep_listening=False
                )
            if not self._all:
                self.reset()
                return SubmitFlowReply(
                    "You don't have any incomplete inspections to submit.",
                    keep_listening=False,
                )
            return self._on_type(t, first_turn=True)

        # ---- In the middle of the conversation ----
        if _CANCEL.search(t):
            self.reset()
            return SubmitFlowReply("Okay, I cancelled the submission.")
        # A different command ("open incomplete", "logout") ends this flow
        if _OTHER_COMMAND.search(t) and not _SUBMIT_INTENT.search(t):
            self.reset()
            return None

        if self._stage == _Stage.ASK_TYPE:
            return self._on_type(t, first_turn=False)
        if self._stage == _Stage.ASK_BUSINESS:
            return self._on_business(t)
        if self._stage == _Stage.ASK_WHICH:
            return self._on_which(t)
        return None

    # ---------------- Step 1: inspection type ----------------

    def _on_type(self, t: str, first_turn: bool) -> SubmitFlowReply:
        mobile = bool(_MOBILE_FOOD.search(t))

        if not mobile and _OTHER_TYPE.search(t):
            self._stage = _Stage.ASK_TYPE
            return SubmitFlowReply(
                "Right now I can only submit Mobile Food inspections. "
                "Say Mobile Food, or say cancel."
            )

        if not mobile:
            # "submit Rolling Bites" -> business already said, type implied
            if first_turn:
                names = self._match_names(t)
                if names:
                    return self._on_business(t)
            if not first_turn and _YES.search(t):
                mobile = True

        if not mobile:
            self._stage = _Stage.ASK_TYPE
            return SubmitFlowReply("Which inspection do you want to submit? Mobile Food?")

        # Mobile Food chosen -> business (maybe already in the same sentence)
        self._stage = _Stage.ASK_BUSINESS
        if self._match_names(t) is None:
            return SubmitFlowReply(
                "Mobile Food. Which business? "
                f"You have incomplete inspections for {self._business_list()}."
            )
        return self._on_business(t)

    # ---------------- Step 2: business name ----------------

    def _on_business(self, t: str) -> SubmitFlowReply:
        self._stage = _Stage.ASK_BUSINESS
        names = self._match_names(t)

        if names is None:
            return SubmitFlowReply(f"Which business? You have {self._business_list()}.")
        if not names:
            return SubmitFlowReply(
                "I couldn't find an incomplete inspection for that business. "
                f"You have {self._business_list()}. Which one?"
            )
        if len(names) > 1:
            return SubmitFlowReply(f"I found {_join(names, 'or')}. Which business?")

        name = names[0]
        lst = [r for r in self._all if _norm(r.business_name) == _norm(name)]
        return self._resolve(name, lst, t)

    def _resolve(
        self, name: str, lst: List[IncompleteInspectionRef], t: str
    ) -> SubmitFlowReply:
        """One inspection -> submit. Several -> use the date / time if
        already said, otherwise ask for it."""
        if len(lst) == 1:
            return self._go(lst[0])

        best = self._best_by_date_time(t, lst)
        if len(best) == 1:
            return self._go(best[0])

        self._choices = best if best else lst
        self._stage = _Stage.ASK_WHICH
        return SubmitFlowReply(
            f"{name} has {len(self._choices)} incomplete inspections: "
            f"{_options(self._choices)}. Which date and time?"
        )

    # ---------------- Step 3: date and time ----------------

    def _on_which(self, t: str) -> SubmitFlowReply:
        by_ordinal = _by_ordinal(t, self._choices)
        if by_ordinal is not None:
            return self._go(by_ordinal)

        best = self._best_by_date_time(t, self._choices)
        if len(best) == 1:
            return self._go(best[0])

        if len(best) > 1:
            self._choices = best
            return SubmitFlowReply(
                f"Still {len(best)} match: {_options(best)}. Please say the time too."
            )
        return SubmitFlowReply(
            f"I couldn't match that. {_options(self._choices)}. "
            f"Say the date and time, like {self._choices[0].spoken_when}, "
            "or say first or second."
        )

    def _go(self, r: IncompleteInspectionRef) -> SubmitFlowReply:
        self.reset()
        return SubmitFlowReply(
            f"Submitting {r.business_name} from {r.spoken_when}. One moment.",
            keep_listening=False,
            inspection_id=r.inspection_id,
        )

    # ---------------- Database ----------------

    def _load_incomplete(self) -> List[IncompleteInspectionRef]:
        uid = self.user_id()
        if self._loader is not None:
            return list(self._loader(uid))
        sql = (
            "SELECT inspection_id, business_name, permit_number, inspection_date, "
            "time_in, time_out FROM MobileFoodInspection"
        )
        args: tuple = ()
        if uid is not None:
            sql += " WHERE user_id = ?"
            args = (uid,)
        sql += " ORDER BY inspection_date DESC, time_in DESC"
        cur = self._db.execute(sql, args)
        cols = [c[0] for c in cur.description]
        return [IncompleteInspectionRef.from_row(dict(zip(cols, row))) for row in cur]

    # ---------------- Business name matching ----------------

    def _match_names(self, t: str) -> Optional[List[str]]:
        """None -> no name words spoken; [] -> words spoken but nothing
        matches; [..] -> best matching distinct business names."""
        tokens = [
            w
            for w in t.split(" ")
            if w
            and ":" not in w
            and w not in _STOP
            and not any(w.startswith(m) and len(w) <= 9 for m in _MONTH_SHORT)
        ]

        # Distinct names (case-insensitive)
        names: Dict[str, str] = {}
        for r in self._all:
            names.setdefault(_norm(r.business_name), r.business_name)

        # 1. Full business name inside the sentence
        full = [
            n
            for n in names
            if len(n) >= 3 and re.search(r"\b" + re.escape(n) + r"\b", t)
        ]
        if full:
            longest = max(len(n) for n in full)
            return [names[n] for n in full if len(n) == longest]

        if not tokens:
            return None

        # 2. Most spoken words found in the name (fuzzy)
        best = 0
        out: List[str] = []
        for norm, original in names.items():
            words = norm.split(" ")
            c = sum(1 for tk in tokens if any(_word_match(tk, w) for w in words))
            if c > best:
                best = c
                out = [original]
            elif c == best and c > 0:
                out.append(original)
        return [] if best == 0 else out

    # ---------------- Date / time matching ----------------

    def _best_by_date_time(
        self, t: str, lst: List[IncompleteInspectionRef]
    ) -> List[IncompleteInspectionRef]:
        """Inspections with the highest date/time score (score > 0)."""
        best = 0
        out: List[IncompleteInspectionRef] = []
        for r in lst:
            s = _score(t, r)
            if s > best:
                best = s
                out = [r]
            elif s == best and s > 0:
                out.append(r)
        return out

    def _business_list(self) -> str:
        names: Dict[str, str] = {}
        for r in self._all:
            names.setdefault(_norm(r.business_name), r.business_name)
        lst = list(names.values())
        if len(lst) > 5:
            return f"{_join(lst[:5], 'and')} and {len(lst) - 5} more"
        return _join(lst, "and")


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _word_match(t: str, w: str) -> bool:
    if t == w:
        return True
    if len(t) >= 3 and w.startswith(t):
        return True
    if len(t) >= 4 and len(w) >= 4:
        return _lev(t, w) <= (2 if len(w) >= 7 else 1)
    return False


def _lev(a: str, b: str) -> int:
    prev = list(range(len(b) + 1))
    for i in range(1, len(a) + 1):
        cur = [i] + [0] * len(b)
        for j in range(1, len(b) + 1):
            cost = 0 if a[i - 1] == b[j - 1] else 1
            cur[j] = min(cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
        prev = cur
    return prev[len(b)]


def _score(t: str, r: IncompleteInspectionRef) -> int:
    score = 0
    rest = t

    # ---- Time ("10:46", "10:46 am", "10 am", "12 20 pm", "at 10 46") ----
    for rx in (_TIME_COLON, _TIME_AM_PM, _TIME_AT):
        for m in rx.finditer(rest):
            h = int(m.group(1))
            mn = int(m.group(2)) if m.group(2) is not None else None
            ap = None
            if rx is not _TIME_AT and m.group(3) is not None:
                ap = m.group(3).replace(" ", "")
            if h > 23:
                continue
            score += _time_score(h, mn, ap, r.hour_in, r.minute_in)
            score += _time_score(h, mn, ap, r.hour_out, r.minute_out) // 2
        rest = rx.sub(" ", rest)

    d = r.date
    if d is None:
        return score

    # ---- today / yesterday ----
    today = date.today()
    day = d.date()
    if re.search(r"\btoday\b", rest):
        score += 4 if day == today else -4
    if re.search(r"\byesterday\b", rest):
        score += 4 if day == today - timedelta(days=1) else -4

    # ---- 2026 10 13 (from "2026-10-13") ----
    for m in _DATE_ISO.finditer(rest):
        mo, da = int(m.group(2)), int(m.group(3))
        score += 5 if (mo == d.month and da == d.day) else -3
    rest = _DATE_ISO.sub(" ", rest)

    # ---- 10/13 or 10/13/2026 ----
    for m in _DATE_NUMERIC.finditer(rest):
        mo, da = int(m.group(1)), int(m.group(2))
        score += 5 if (mo == d.month and da == d.day) else -3
    rest = _DATE_NUMERIC.sub(" ", rest)

    # ---- Month name ("october", "oct") ----
    for w in rest.split(" "):
        idx = next(
            (i for i, m in enumerate(_MONTH_SHORT) if len(w) >= 3 and w.startswith(m) and len(w) <= 9),
            -1,
        )
        if idx >= 0:
            score += 2 if idx + 1 == d.month else -3

    # ---- Day of month ("13", "13th") ----
    for m in _DAY_NUMBER.finditer(rest):
        n = int(m.group(1))
        if 1 <= n <= 31 and n == d.day:
            score += 2

    return score


def _time_score(h: int, mn: Optional[int], ap: Optional[str], rh: Optional[int], rm: Optional[int]) -> int:
    if rh is None:
        return 0
    hour = h
    if ap == "pm" and hour < 12:
        hour += 12
    if ap == "am" and hour == 12:
        hour = 0
    hour_ok = hour == rh if ap is not None else (hour == rh or hour + 12 == rh)
    if not hour_ok:
        return 0
    if mn is None:
        return 2
    return 4 if mn == rm else 0


def _by_ordinal(t: str, lst: List[IncompleteInspectionRef]) -> Optional[IncompleteInspectionRef]:
    """"first", "the second one", "number 2", "last", "latest", "oldest"."""
    words = {"first": 0, "second": 1, "third": 2, "fourth": 3, "fifth": 4}
    for k, v in words.items():
        if re.search(r"\b" + k + r"\b", t) and v < len(lst):
            return lst[v]
    num = re.search(r"\b(?:number|option) (\d)\b", t)
    if num:
        i = int(num.group(1)) - 1
        if 0 <= i < len(lst):
            return lst[i]
    if re.search(r"\b(last|latest|newest|most recent)\b", t):
        return lst[0]  # sorted newest first
    if re.search(r"\b(oldest|earliest)\b", t):
        return lst[-1]
    return None


def _norm(s: str) -> str:
    """lower case, keep letters, digits, ':' and '/'; "a.m." -> "a m"."""
    s = re.sub(r"[^a-z0-9:/ ]", " ", s.lower())
    return re.sub(r"\s+", " ", s).strip()


def _options(lst: Sequence[IncompleteInspectionRef]) -> str:
    shown = list(lst[:4])
    parts = [f"{i + 1}, {r.spoken_when}" for i, r in enumerate(shown)]
    more = f"; and {len(lst) - len(shown)} more" if len(lst) > len(shown) else ""
    return "; ".join(parts) + more


def _join(items: Sequence[str], word: str) -> str:
    if len(items) <= 1:
        return "".join(items)
    return f"{', '.join(items[:-1])} {word} {items[-1]}"
