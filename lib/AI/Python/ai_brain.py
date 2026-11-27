"""VoiceAssistantBrain - Python port of AIBrain.dart.

A small conversation manager for the AI Guide. It understands requests
even with wrong spelling / pronunciation (fuzzy + phonetic matching),
remembers what it asked, and asks follow-up questions until it has
everything it needs:

 * "open incomplete"            -> Which section? -> opens the list
 * "open Rolling Bites"         -> New or Incomplete? (if in both)
 * "how many OUT / IN / NO / NA / COS / R"
                                -> section -> business -> exact counts
 * "open the PDF"               -> section -> business -> Email tab
 * "submit"                     -> section -> business -> API not ready
 * "how many incomplete" / "list incomplete"
 * "cancel", "say again", "help"

``handle`` returns None when the request is not one of these, so the
dashboard can fall back to its normal menu commands.

The Dart version is async; this port is synchronous. The database is any
object that implements the ``MobileFoodDB`` methods below.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from enum import Enum, auto
from typing import Callable, Dict, Iterable, List, Optional, Protocol, Sequence, Set


# =====================================================================
#  Data the brain needs (replace with your own models if you like -
#  only the attribute names matter)
# =====================================================================


@dataclass
class MobileFoodPermit:
    id: int
    business_name: str


@dataclass
class MobileFoodInspection:
    inspection_id: str
    business_name: str


@dataclass
class MobileFoodAnswer:
    item_id: int
    result: Optional[str]  # IN / OUT / NO / NA
    cos: bool = False
    repeat: bool = False


@dataclass
class ChecklistItem:
    id: int
    serial_number: int


@dataclass
class ChecklistPart:
    items: List[ChecklistItem]


@dataclass
class ChecklistSection:
    parts: List[ChecklistPart]


@dataclass
class MobileFoodFinalSubmit:
    pic_name: str = ""
    pic_sign_date: Optional[str] = None
    inspector_name: str = ""
    inspector_sign_date: Optional[str] = None


class MobileFoodDB(Protocol):
    def get_incomplete_mobile_food_inspections(
        self, user_id: int
    ) -> List[MobileFoodInspection]: ...  # newest first

    def get_mobile_food_answers(self, inspection_id: str) -> List[MobileFoodAnswer]: ...

    def get_mobile_food_checklist_tree(self) -> List[ChecklistSection]: ...

    def get_mobile_food_final_submit(
        self, inspection_id: str
    ) -> Optional[MobileFoodFinalSubmit]: ...


# =====================================================================
#  Reply
# =====================================================================


@dataclass
class BrainReply:
    text: str
    keep_listening: bool = True  # keep the microphone open for the answer
    after_speak: Optional[Callable[[], None]] = None  # run after speaking


# =====================================================================
#  Internal types
# =====================================================================


class _Intent(Enum):
    OPEN_INCOMPLETE = auto()
    OPEN_NEW = auto()
    OPEN_BUSINESS = auto()
    LIST_INCOMPLETE = auto()
    COUNTS = auto()
    OPEN_PDF = auto()
    SUBMIT = auto()


class _Slot(Enum):
    SECTION = auto()
    BUSINESS = auto()
    TARGET = auto()
    CONFIRM = auto()
    OFFER_PDF = auto()


class _Kind(Enum):
    PERMIT = auto()
    INCOMPLETE = auto()


@dataclass
class _Detected:
    intent: _Intent
    codes: Set[str] = field(default_factory=set)


@dataclass
class _Candidate:
    name: str
    kind: _Kind
    permit_id: Optional[int] = None
    inspection_id: Optional[str] = None


@dataclass
class _Match:
    accepted: Optional[_Candidate] = None
    suggested: Optional[_Candidate] = None
    # Several names sound alike -> ask "Which one, A or B?"
    choices: List[_Candidate] = field(default_factory=list)


class _Pending:
    def __init__(self, intent: _Intent) -> None:
        self.intent = intent
        self.section: Optional[str] = None
        self.business: Optional[_Candidate] = None
        self.suggested: Optional[_Candidate] = None
        self.choices: List[_Candidate] = []
        self.target: Optional[_Kind] = None
        self.codes: Set[str] = set()

        self.awaiting: Optional[_Slot] = None
        self.options: List[_Candidate] = []
        self.question = ""
        self.retries = 0
        self.asked_at = datetime.now()


# =====================================================================
#  Concepts (fuzzy keyword sets)
# =====================================================================

_INCOMPLETE_WORDS = [
    "incomplete", "in complete", "uncomplete", "not complete",
    "incompleted", "incomplete inspection", "unfinished", "pending",
    "draft", "drafts", "saved inspection", "saved inspections",
]
_MOBILE_FOOD_WORDS = [
    "mobile food", "mobile foods", "food truck", "food trucks",
    "mobile", "mobil food", "noble food", "mobile foot", "mobile fruit",
]
_SUBMIT_WORDS = [
    "submit", "submission", "submitted", "summit", "sub mit",
    "send to server", "upload",
]
_PDF_WORDS = [
    "pdf", "p d f", "pdf report", "report", "email", "e mail", "inspection report",
]
_ASK_WORDS = [
    "how many", "how much", "number of", "count", "total", "tell me",
    "what is", "what are", "status", "summary", "details", "result",
    "results", "list", "show me", "give me",
]
_RESULT_WORDS = [
    "selected", "marked", "items", "item", "answers", "answered",
    "results", "result", "status", "summary", "compliance", "violations",
    "violation", "checked",
]
_LIST_WORDS = ["list", "which", "what are", "all", "names"]
_NEW_WORDS = [
    "new inspection", "start inspection", "start a new", "start new",
    "begin inspection", "create inspection", "new one",
]
_CANCEL_WORDS = [
    "cancel", "never mind", "nevermind", "forget it", "leave it",
    "skip it", "no thanks", "no thank you",
]
_HELP_WORDS = ["help", "what can you do", "what can i say", "commands", "how do i use"]
_SAY_AGAIN_WORDS = [
    "say again", "say that again", "repeat that", "what did you say",
    "pardon", "come again", "one more time",
]
_YES_WORDS = {
    "yes", "yeah", "yep", "yup", "sure", "correct", "right", "ok",
    "okay", "please", "exactly", "affirmative", "ya", "yah", "yes please",
}
_NO_WORDS = {"no", "nope", "nah", "not", "wrong", "negative"}

_HELP_TEXT = (
    "You can say: open incomplete, open new, or a business name. "
    "Ask how many IN, OUT, not observed, not applicable, corrected on "
    "site or repeat items an inspection has. Say open the PDF, submit, "
    "or list incomplete inspections. Say cancel to stop a question."
)

# Words ignored when matching business names
_STOP_WORDS = {
    "open", "start", "show", "find", "search", "select", "pick", "choose",
    "go", "to", "the", "a", "an", "and", "of", "for", "with", "at", "me",
    "my", "please", "can", "could", "would", "you", "i", "want", "need",
    "know", "tell", "how", "many", "much", "number", "count", "total",
    "items", "item", "selected", "marked", "pdf", "p", "d", "f", "report",
    "email", "e", "mail", "submit", "mobile", "food", "section", "business",
    "name", "new", "incomplete", "inspection", "inspections", "permit",
    "permits", "list", "is", "are", "was", "were", "it", "this", "that",
    "from", "about", "status", "view", "see", "check", "give", "what",
    "which", "there", "does", "do", "have", "has", "did", "in", "out", "no",
    "na", "n", "o", "cos", "c", "s", "r", "repeat", "compliance", "not",
    "observed", "applicable", "corrected", "on", "site", "okay", "ok", "yes",
    "hey", "quincy", "results", "result", "summary", "details", "data",
    "info", "information", "answers", "answered", "one", "now", "just", "get",
    "let", "lets", "us", "up", "its", "all", "violations", "violation",
    "saved", "pending", "draft", "complete", "into", "under", "then", "also",
    "again",
}

# Common words inside business names that carry no meaning
_NAME_NOISE = {"the", "and", "of", "llc", "inc", "co", "corp", "ltd"}

# ---- Result codes ("how many OUT", "COS count" ...) ----
_CODE_ORDER = ["IN", "OUT", "NO", "NA", "COS", "R"]
_CODE_SPOKEN = {
    "IN": "in compliance",
    "OUT": "out of compliance",
    "NO": "not observed",
    "NA": "not applicable",
    "COS": "corrected on site",
    "R": "repeat",
}
_CODE_PATTERNS = {
    "OUT": r"out of compliance|outs|out",
    "IN": r"in compliance|ins|in(?=\s*(?:$|and\b|or\b|items?\b|count\b|"
    r"selected\b|marked\b|for\b|answers\b))",
    "NO": r"not observed|n o s|n o|nos|no",
    "NA": r"not applicable|n a s|n a|nas|na",
    "COS": r"corrected on site|corrected|c o s|cos|coss|cost|course|cause",
    "R": r"repeat violations|repeat violation|repeats|repeat|r",
}
_CODE_LEAD = (
    r"(?:how many|number of|count of|count|total|and|or|also|plus)"
    r"\s+(?:items?\s+)?(?:are\s+|were\s+|is\s+)?"
    r"(?:marked\s+|selected\s+(?:as\s+)?|set\s+(?:to\s+)?)?"
)
_CODE_REGEXES = {
    code: (
        re.compile(r"\b" + _CODE_LEAD + "(?:" + alts + r")\b"),
        re.compile(
            r"\b(?:" + alts + r")\s+(?:count|items|item|selected|marked|answers|total)\b"
        ),
    )
    for code, alts in _CODE_PATTERNS.items()
}

_ACCEPT = 0.78
_MAYBE = 0.6


# =====================================================================
#  The brain
# =====================================================================


class VoiceAssistantBrain:
    MOBILE_FOOD = "Mobile Food"
    STEP_FINAL_SUBMIT = 3
    STEP_EMAIL = 4

    def __init__(
        self,
        *,
        permits: Callable[[], List[MobileFoodPermit]],
        user_id: Callable[[], Optional[int]],
        menu_titles: Callable[[], List[str]],
        open_permit_list: Callable[..., None],  # (query=None, permit_id=None)
        open_incomplete_list: Callable[[], None],
        open_inspection: Callable[[str, int], None],  # (inspection_id, step)
        db: MobileFoodDB,
    ) -> None:
        self.permits = permits
        self.user_id = user_id
        self.menu_titles = menu_titles
        self.open_permit_list = open_permit_list
        self.open_incomplete_list = open_incomplete_list
        self.open_inspection = open_inspection
        self._db = db
        self._pending: Optional[_Pending] = None
        self._last_said = ""

    # ------------------------------------------------------------------
    #  Entry point
    # ------------------------------------------------------------------

    def handle(self, raw: str) -> Optional[BrainReply]:
        text = _norm(raw)
        if not text:
            return None
        tokens = text.split(" ")

        # Questions expire after 2 minutes
        p = self._pending
        if p is not None and datetime.now() - p.asked_at > timedelta(minutes=2):
            self._pending = None

        # ---- Always available ----
        if self._has_any(text, tokens, _SAY_AGAIN_WORDS) and self._last_said:
            return BrainReply(self._last_said, keep_listening=self._pending is not None)
        if (
            self._has_any(text, tokens, _HELP_WORDS)
            and self._detect_intent(text, tokens) is None
        ):
            return self._say(_HELP_TEXT, keep_listening=self._pending is not None)
        if self._pending is not None and self._has_any(text, tokens, _CANCEL_WORDS):
            self._pending = None
            return self._say("Okay, cancelled. What would you like to do next?")

        fresh = self._detect_intent(text, tokens)

        # ---- Answer to a question I asked ----
        if self._pending is not None:
            pending = self._pending
            # "how many OUT for Rolling Bites" while I was asking -> keep codes
            if fresh is not None and fresh.intent == pending.intent and fresh.codes:
                pending.codes = fresh.codes
            reply = self._answer(pending, text, tokens)
            if reply is not None:
                return reply

            # Not an answer, but a new clear request -> start over with it
            if fresh is not None:
                self._pending = None
                return self._start(fresh, text, tokens)
            return self._reask(pending)

        # ---- New request ----
        if fresh is not None:
            return self._start(fresh, text, tokens)
        return self._business_only(text, tokens)

    # ------------------------------------------------------------------
    #  Intent detection
    # ------------------------------------------------------------------

    def _detect_intent(self, text: str, t: List[str]) -> Optional[_Detected]:
        codes = _codes_in(text)
        incomplete = self._has_any(text, t, _INCOMPLETE_WORDS)
        asking = self._has_any(text, t, _ASK_WORDS)

        if self._has_any(text, t, _SUBMIT_WORDS):
            return _Detected(_Intent.SUBMIT)
        if self._has_any(text, t, _PDF_WORDS):
            return _Detected(_Intent.OPEN_PDF)

        if codes or (asking and self._has_any(text, t, _RESULT_WORDS)):
            return _Detected(_Intent.COUNTS, codes)
        if incomplete and (asking or self._has_any(text, t, _LIST_WORDS)):
            return _Detected(_Intent.LIST_INCOMPLETE)
        if incomplete:
            return _Detected(_Intent.OPEN_INCOMPLETE)
        if self._mentions_new(text, t):
            return _Detected(_Intent.OPEN_NEW)
        return None

    # ------------------------------------------------------------------
    #  Start a request
    # ------------------------------------------------------------------

    def _start(self, d: _Detected, text: str, tokens: List[str]) -> BrainReply:
        p = _Pending(d.intent)
        p.codes = d.codes

        # Business name said in the same sentence?
        pool = self._pool_for(p.intent)
        if pool:
            m = self._best_match(pool, text, tokens)
            if m.accepted is not None:
                p.business = m.accepted
            elif m.suggested is not None:
                p.suggested = m.suggested
                p.choices = m.choices

        if self._mentions_mobile_food(text, tokens):
            p.section = self.MOBILE_FOOD
        elif p.business is None:
            # "open pool incomplete" -> another dashboard section
            other = self._other_section(text, tokens)
            if other is not None:
                return self._only_mobile_food(other)
        return self._advance(p)

    def _business_only(self, text: str, tokens: List[str]) -> Optional[BrainReply]:
        """Plain business name with no other request ("Rolling Bites")."""
        # "open food inspection", "pool" ... are menu commands, not businesses
        if self._other_section(text, tokens) is not None:
            return None

        pool = self._incomplete_pool() + self._new_pool()
        if not pool:
            return None

        m = self._best_match(pool, text, tokens, strict=True)
        if m.accepted is None and m.suggested is None:
            return None

        p = _Pending(_Intent.OPEN_BUSINESS)
        p.section = self.MOBILE_FOOD
        if m.accepted is not None:
            p.business = m.accepted
        else:
            p.suggested = m.suggested
            p.choices = m.choices
        return self._advance(p)

    # ------------------------------------------------------------------
    #  Ask for what is missing, then act
    # ------------------------------------------------------------------

    def _advance(self, p: _Pending) -> BrainReply:
        # 1) Section
        if p.section is None:
            return self._ask(p, _Slot.SECTION, "Which section? Mobile Food?")

        if p.intent == _Intent.OPEN_NEW:
            self._pending = None
            b = p.business
            return self._say(
                "Opening Mobile Food permits. Pick a business to start."
                if b is None
                else f"Opening {b.name} in Mobile Food permits.",
                keep_listening=False,
                after_speak=lambda: self.open_permit_list(
                    query=b.name if b else None, permit_id=b.permit_id if b else None
                ),
            )

        if p.intent == _Intent.OPEN_INCOMPLETE:
            b = p.business or p.suggested
            if b is None:
                self._pending = None
                return self._say(
                    "Opening your incomplete Mobile Food inspections.",
                    keep_listening=False,
                    after_speak=self.open_incomplete_list,
                )
            if p.business is None:
                return self._confirm(p)
            return self._open_incomplete_inspection(b, 0)

        if p.intent == _Intent.LIST_INCOMPLETE:
            return self._list_incomplete()

        if p.intent == _Intent.OPEN_BUSINESS:
            if p.business is None:
                if p.suggested is not None:
                    return self._confirm(p)
                return self._ask_business(p, self._incomplete_pool() + self._new_pool())
            return self._open_business(p)

        # counts / openPdf / submit
        pool = self._incomplete_pool()
        if not pool:
            self._pending = None
            return self._say(
                "You have no incomplete Mobile Food inspections.", keep_listening=False
            )
        if p.business is None:
            if p.suggested is not None:
                return self._confirm(p)
            return self._ask_business(p, pool)
        if p.intent == _Intent.COUNTS:
            return self._counts(p)
        if p.intent == _Intent.OPEN_PDF:
            return self._open_pdf(p.business)
        return self._submit(p.business)

    def _ask(
        self,
        p: _Pending,
        slot: _Slot,
        question: str,
        options: Optional[List[_Candidate]] = None,
    ) -> BrainReply:
        p.awaiting = slot
        p.options = list(options or [])
        p.question = question
        p.asked_at = datetime.now()
        self._pending = p
        return self._say(question)

    def _ask_business(self, p: _Pending, pool: List[_Candidate]) -> BrainReply:
        names = _unique_names(pool)
        if len(names) == 1:
            q = f"Which business name? You have {names[0]}."
        elif len(names) <= 4:
            q = f"Which business name? {_join_or(names)}?"
        else:
            q = "Which business name?"
        return self._ask(p, _Slot.BUSINESS, q, options=pool)

    def _confirm(self, p: _Pending) -> BrainReply:
        if len(p.choices) > 1:
            options = p.choices
            p.choices = []
            return self._ask(
                p,
                _Slot.BUSINESS,
                f"Which one, {_join_or(_unique_names(options))}?",
                options=options,
            )
        return self._ask(p, _Slot.CONFIRM, f"Did you mean {p.suggested.name}?")

    def _reask(self, p: _Pending) -> BrainReply:
        p.retries += 1
        if p.retries > 2:
            self._pending = None
            return self._say(
                "Sorry, I couldn't get that. Let's start again. What would you like to do?"
            )
        hint = {
            _Slot.SECTION: "Please say Mobile Food, or say cancel.",
            _Slot.BUSINESS: "I could not find that business. Please say the "
            "business name again, or say cancel.",
            _Slot.TARGET: "Please say New or Incomplete.",
            _Slot.CONFIRM: "Please say yes or no.",
            _Slot.OFFER_PDF: "Please say yes or no.",
        }.get(p.awaiting, "")
        p.asked_at = datetime.now()
        return self._say(f"Sorry. {hint}")

    def _only_mobile_food(self, section: str) -> BrainReply:
        return self._say(f"Right now I can do that only for Mobile Food, not {section}.")

    # ------------------------------------------------------------------
    #  Answers to my questions
    # ------------------------------------------------------------------

    def _answer(self, p: _Pending, text: str, t: List[str]) -> Optional[BrainReply]:
        a = p.awaiting

        if a == _Slot.SECTION:
            if self._mentions_mobile_food(text, t) or self._is_yes(t):
                p.section = self.MOBILE_FOOD
                # "Mobile Food, Rolling Bites" -> take the name too
                if p.business is None and p.suggested is None:
                    pool = self._pool_for(p.intent)
                    if pool:
                        m = self._best_match(pool, text, t)
                        if m.accepted is not None:
                            p.business = m.accepted
                return self._advance(p)
            if self._other_section(text, t) is not None:
                p.asked_at = datetime.now()
                return self._say(
                    "Right now I can do that only for Mobile Food. "
                    "Say Mobile Food, or say cancel."
                )
            return None

        if a == _Slot.TARGET:
            if self._has_any(text, t, _INCOMPLETE_WORDS):
                p.target = _Kind.INCOMPLETE
                return self._open_business(p)
            if self._mentions_new(text, t):
                p.target = _Kind.PERMIT
                return self._open_business(p)
            return None

        if a == _Slot.BUSINESS:
            picked = self._pick_option(p.options, text, t)
            if picked.accepted is not None:
                p.business = picked.accepted
                return self._advance(p)
            if picked.suggested is not None:
                p.suggested = picked.suggested
                p.choices = picked.choices
                return self._confirm(p)
            return None

        if a == _Slot.CONFIRM:
            def pool_for_confirm():
                if p.intent == _Intent.OPEN_BUSINESS:
                    return self._incomplete_pool() + self._new_pool()
                return self._incomplete_pool()

            if self._is_yes(t):
                p.business = p.suggested
                p.suggested = None
                return self._advance(p)
            if self._is_no(t):
                p.suggested = None
                return self._ask_business(p, pool_for_confirm())
            # They may have said the right name directly
            m = self._best_match(pool_for_confirm(), text, t)
            if m.accepted is not None:
                p.business = m.accepted
                p.suggested = None
                return self._advance(p)
            return None

        if a == _Slot.OFFER_PDF:
            if self._is_yes(t):
                self._pending = None
                return self._open_pdf(p.business)
            if self._is_no(t):
                self._pending = None
                return self._say("Okay. Anything else?")
            return None

        return None

    # ------------------------------------------------------------------
    #  Actions
    # ------------------------------------------------------------------

    def _open_business(self, p: _Pending) -> BrainReply:
        b = p.business
        key = _norm(b.name)
        new_match = _first_with_name(self._new_pool(), key)
        inc_match = _first_with_name(self._incomplete_pool(), key)

        target = p.target
        if target is None:
            if new_match is not None and inc_match is not None:
                return self._ask(
                    p,
                    _Slot.TARGET,
                    f"{b.name} is in both New and Incomplete. "
                    "Where should I open it, New or Incomplete?",
                )
            target = _Kind.INCOMPLETE if inc_match is not None else _Kind.PERMIT

        if target == _Kind.INCOMPLETE:
            if inc_match is None:
                self._pending = None
                return self._say(
                    f"{b.name} has no incomplete inspection. "
                    f'Say "open {b.name} new" to start one.'
                )
            return self._open_incomplete_inspection(inc_match, 0)

        self._pending = None
        permit = new_match or b
        return self._say(
            f"Opening {permit.name} in Mobile Food permits.",
            keep_listening=False,
            after_speak=lambda: self.open_permit_list(
                query=permit.name, permit_id=permit.permit_id
            ),
        )

    def _open_incomplete_inspection(self, c: _Candidate, step: int) -> BrainReply:
        self._pending = None
        count = sum(1 for x in self._incomplete_pool() if _norm(x.name) == _norm(c.name))
        extra = (
            f" You have {count} for this business; I opened the latest."
            if count > 1
            else ""
        )
        return self._say(
            f"Opening the incomplete inspection for {c.name}.{extra}",
            keep_listening=False,
            after_speak=lambda: self.open_inspection(c.inspection_id, step),
        )

    def _list_incomplete(self) -> BrainReply:
        pool = self._incomplete_pool()
        names = _unique_names(pool)
        if not names:
            self._pending = None
            return self._say("You have no incomplete Mobile Food inspections.")
        p = _Pending(_Intent.OPEN_INCOMPLETE)
        p.section = self.MOBILE_FOOD
        lst = (
            f": {_join_and(names)}"
            if len(names) <= 6
            else f". The latest are {_join_and(names[:5])}"
        )
        word = "inspection" if len(names) == 1 else "inspections"
        return self._ask(
            p,
            _Slot.BUSINESS,
            f"You have {len(names)} incomplete Mobile Food {word}{lst}. "
            "Say a business name to open one.",
            options=pool,
        )

    def _counts(self, p: _Pending) -> BrainReply:
        self._pending = None
        b = p.business
        answers = self._db.get_mobile_food_answers(b.inspection_id)
        tree = self._db.get_mobile_food_checklist_tree()

        # itemId -> serial number, in checklist order
        serials: Dict[int, str] = {}
        total = 0
        for s in tree:
            for part in s.parts:
                for i in part.items:
                    serials[i.id] = str(i.serial_number)
                    total += 1

        by_code: Dict[str, List[str]] = {c: [] for c in _CODE_ORDER}
        answered = 0
        for a in answers:
            serial = serials.get(a.item_id)
            if serial is None:
                continue  # item no longer in checklist
            if a.result is not None:
                answered += 1
                if a.result in by_code:
                    by_code[a.result].append(serial)
            if a.cos:
                by_code["COS"].append(serial)
            if a.repeat:
                by_code["R"].append(serial)
        for lst in by_code.values():
            lst.sort(key=lambda x: int(x) if x.lstrip("-").isdigit() else 0)

        if not p.codes:
            def n(c: str) -> str:
                return f"{len(by_code[c])} {_CODE_SPOKEN[c]}"

            return self._say(
                f"For {b.name}: {n('IN')}, {n('OUT')}, {n('NO')}, {n('NA')}, "
                f"{n('COS')}, and {n('R')}. "
                f"{answered} of {total} items are answered.",
                keep_listening=False,
            )

        parts: List[str] = []
        for c in [c for c in _CODE_ORDER if c in p.codes]:
            lst = by_code[c]
            if not lst:
                parts.append(f"No items are marked {_CODE_SPOKEN[c]}.")
            else:
                shown = (
                    f"{', '.join(lst[:10])} and {len(lst) - 10} more"
                    if len(lst) > 10
                    else _join_and(lst)
                )
                one = len(lst) == 1
                parts.append(
                    f"{len(lst)} {'item is' if one else 'items are'} marked "
                    f"{_CODE_SPOKEN[c]}: item{'' if one else 's'} {shown}."
                )
        return self._say(f"For {b.name}: {' '.join(parts)}", keep_listening=False)

    def _open_pdf(self, b: _Candidate) -> BrainReply:
        self._pending = None
        f = self._db.get_mobile_food_final_submit(b.inspection_id)
        ready = (
            f is not None
            and bool(f.pic_sign_date or "")
            and bool((f.pic_name or "").strip())
            and bool(f.inspector_sign_date or "")
            and bool((f.inspector_name or "").strip())
        )
        if not ready:
            return self._say(
                f"{b.name} still needs the Final Submit dates and names before the "
                "PDF can be made. Opening Final Submit.",
                keep_listening=False,
                after_speak=lambda: self.open_inspection(
                    b.inspection_id, self.STEP_FINAL_SUBMIT
                ),
            )
        return self._say(
            f"Opening the PDF for {b.name}.",
            keep_listening=False,
            after_speak=lambda: self.open_inspection(b.inspection_id, self.STEP_EMAIL),
        )

    def _submit(self, b: _Candidate) -> BrainReply:
        p = _Pending(_Intent.OPEN_PDF)
        p.section = self.MOBILE_FOOD
        p.business = b
        return self._ask(
            p,
            _Slot.OFFER_PDF,
            "Submitting to the server is not connected yet, so I cannot submit "
            f"{b.name} right now. Its data is saved on this device. "
            "Would you like me to open its PDF instead?",
        )

    # ------------------------------------------------------------------
    #  Data pools
    # ------------------------------------------------------------------

    def _pool_for(self, i: _Intent) -> List[_Candidate]:
        if i == _Intent.OPEN_NEW:
            return self._new_pool()
        if i == _Intent.OPEN_BUSINESS:
            return self._incomplete_pool() + self._new_pool()
        if i == _Intent.LIST_INCOMPLETE:
            return []
        return self._incomplete_pool()

    def _new_pool(self) -> List[_Candidate]:
        return [
            _Candidate(p.business_name.strip(), _Kind.PERMIT, permit_id=p.id)
            for p in self.permits()
            if p.business_name.strip()
        ]

    def _incomplete_pool(self) -> List[_Candidate]:
        """Newest first (the DB orders by updated_at DESC)."""
        uid = self.user_id()
        if uid is None:
            return []
        return [
            _Candidate(i.business_name.strip(), _Kind.INCOMPLETE, inspection_id=i.inspection_id)
            for i in self._db.get_incomplete_mobile_food_inspections(uid)
            if i.business_name.strip()
        ]

    # ------------------------------------------------------------------
    #  Fuzzy business matching
    # ------------------------------------------------------------------

    def _best_match(
        self, pool: List[_Candidate], text: str, tokens: List[str], strict: bool = False
    ) -> _Match:
        stop = set(_STOP_WORDS)
        if strict:
            stop |= self._menu_words()
        said = [w for w in tokens if w and w not in stop]
        if not said:
            return _Match()

        # Best score per unique business name
        best: Dict[str, tuple] = {}
        for c in pool:
            key = _norm(c.name)
            s = _name_score(text, said, key)
            cur = best.get(key)
            if cur is None or s > cur[1]:
                best[key] = (c, s)
        ranked = sorted(best.values(), key=lambda x: -x[1])
        if not ranked:
            return _Match()

        top = ranked[0]
        second = ranked[1] if len(ranked) > 1 else None
        close = (
            top[1] < 1
            and second is not None
            and second[1] >= _MAYBE
            and top[1] - second[1] < 0.06
        )

        if top[1] >= _ACCEPT and not close:
            return _Match(accepted=top[0])
        if top[1] >= _MAYBE:
            choices = (
                [x[0] for x in ranked if x[1] >= _MAYBE and top[1] - x[1] < 0.06][:3]
                if close
                else []
            )
            return _Match(suggested=top[0], choices=choices)
        return _Match()

    def _pick_option(self, options: List[_Candidate], text: str, t: List[str]) -> _Match:
        """Answer to "Which business?" - a name, or "first / second ..."."""
        if not options:
            return _Match()
        names = _unique_names(options)
        ordinals = {
            "first": 0, "one": 0, "1": 0, "1st": 0,
            "second": 1, "two": 1, "2": 1, "2nd": 1,
            "third": 2, "three": 2, "3": 2, "3rd": 2,
            "fourth": 3, "four": 3, "4": 3, "4th": 3,
        }
        if len(t) <= 3:
            for w in t:
                i = len(names) - 1 if w == "last" else ordinals.get(w)
                if i is not None and i < len(names):
                    return _Match(accepted=_first_with_name(options, _norm(names[i])))
        return self._best_match(options, text, t)

    # ------------------------------------------------------------------
    #  Concept helpers
    # ------------------------------------------------------------------

    def _menu_words(self) -> Set[str]:
        out: Set[str] = set()
        for t in self.menu_titles():
            out.update(w for w in _norm(t).split(" ") if len(w) > 2)
        return out

    def _mentions_mobile_food(self, text: str, t: List[str]) -> bool:
        return self._has_any(text, t, _MOBILE_FOOD_WORDS)

    def _mentions_new(self, text: str, t: List[str]) -> bool:
        return "new" in t or self._has_any(text, t, _NEW_WORDS)

    def _other_section(self, text: str, t: List[str]) -> Optional[str]:
        """Another dashboard section was named (e.g. "Pool", "Tobacco")."""
        for title in self.menu_titles():
            n = _norm(title)
            if not n or "mobile" in n:
                continue
            if self._has_any(text, t, [n]):
                return title
        return None

    @staticmethod
    def _is_no(t: List[str]) -> bool:
        return bool(t) and t[0] in _NO_WORDS

    def _is_yes(self, t: List[str]) -> bool:
        return any(w in _YES_WORDS for w in t) and not self._is_no(t)

    def _say(
        self,
        text: str,
        keep_listening: bool = True,
        after_speak: Optional[Callable[[], None]] = None,
    ) -> BrainReply:
        self._last_said = text
        return BrainReply(text, keep_listening=keep_listening, after_speak=after_speak)

    def _has_any(self, text: str, tokens: List[str], variants: Iterable[str]) -> bool:
        """True when the utterance contains one of [variants] - exactly, or
        close enough (spelling / pronunciation / split words)."""
        padded = f" {text} "
        for v in variants:
            if f" {v} " in padded:
                return True
            vt = v.split(" ")
            joined = v.replace(" ", "")
            # Short words must be exact (in, no, pdf, new ...)
            if len(joined) <= 4:
                continue
            for size in {len(vt) - 1, len(vt), len(vt) + 1}:
                if size < 1 or size > len(tokens):
                    continue
                for i in range(len(tokens) - size + 1):
                    window = "".join(tokens[i:i + size])
                    if _similar_word(window, joined):
                        return True
        return False


# =====================================================================
#  Module-level helpers
# =====================================================================


def _codes_in(text: str) -> Set[str]:
    found: Set[str] = set()
    for code, (before, after) in _CODE_REGEXES.items():
        if before.search(text) or after.search(text):
            found.add(code)
    return found


def _first_with_name(pool: List[_Candidate], norm_name: str) -> Optional[_Candidate]:
    for c in pool:
        if _norm(c.name) == norm_name:
            return c
    return None


def _unique_names(pool: List[_Candidate]) -> List[str]:
    seen: Set[str] = set()
    out: List[str] = []
    for c in pool:
        k = _norm(c.name)
        if k not in seen:
            seen.add(k)
            out.append(c.name)
    return out


def _name_score(text: str, said: List[str], name: str) -> float:
    """0..1 - how well the spoken words match a business name."""
    if not name:
        return 0.0
    # Whole name said -> certain; the longer name wins
    if f" {name} " in f" {text} ":
        return 1 + len(name) / 1000

    name_tokens = [w for w in name.split(" ") if w and w not in _NAME_NOISE]
    if not name_tokens:
        return 0.0

    # Precision: spoken words found in the name
    matched_sum = 0.0
    matched = 0
    unmatched = 0
    for w in said:
        b = 0.0
        for i in range(len(name_tokens)):
            b = max(b, _token_sim(w, name_tokens[i]))
            if i + 1 < len(name_tokens):
                b = max(b, _token_sim(w, name_tokens[i] + name_tokens[i + 1]))
        if b >= 0.75:
            matched += 1
            matched_sum += b
        else:
            unmatched += 1
    if matched == 0:
        return 0.0
    precision = matched_sum / (matched + 0.35 * unmatched)

    # Coverage: name words that were said
    cover = 0.0
    for n in name_tokens:
        b = 0.0
        for i in range(len(said)):
            b = max(b, _token_sim(said[i], n))
            if i + 1 < len(said):
                b = max(b, _token_sim(said[i] + said[i + 1], n))
        if b >= 0.75:
            cover += b
    coverage = cover / len(name_tokens)

    return precision * (0.7 + 0.3 * coverage)


def _norm(s: str) -> str:
    s = s.lower().replace("&", " and ")
    s = re.sub(r"[^a-z0-9 ]", " ", s)
    return re.sub(r"\s+", " ", s).strip()


def _join(lst: Sequence[str], word: str) -> str:
    if not lst:
        return ""
    if len(lst) == 1:
        return lst[0]
    return f"{', '.join(lst[:-1])} {word} {lst[-1]}"


def _join_and(lst: Sequence[str]) -> str:
    return _join(lst, "and")


def _join_or(lst: Sequence[str]) -> str:
    return _join(lst, "or")


def _similar_word(a: str, b: str) -> bool:
    if a == b:
        return True
    if min(len(a), len(b)) < 5:
        return False
    r = _ratio(a, b)
    if r >= 0.82:
        return True
    return r >= 0.65 and _phonetic(a) == _phonetic(b)


def _token_sim(a: str, b: str) -> float:
    if a == b:
        return 1.0
    if len(a) <= 2 or len(b) <= 2:
        return 0.0
    # Partial word ("roll" for "rolling") or plural ("bite" / "bites")
    if len(a) >= 3 and b.startswith(a):
        return 0.86
    if len(b) >= 3 and a.startswith(b):
        return 0.86
    r = _ratio(a, b)
    if _phonetic(a) == _phonetic(b):
        return max(r, 0.88)
    return r


def _ratio(a: str, b: str) -> float:
    m = max(len(a), len(b))
    if m == 0:
        return 1.0
    return 1 - _levenshtein(a, b) / m


def _levenshtein(a: str, b: str) -> int:
    if a == b:
        return 0
    if not a:
        return len(b)
    if not b:
        return len(a)
    prev = list(range(len(b) + 1))
    for i in range(1, len(a) + 1):
        cur = [i] + [0] * len(b)
        for j in range(1, len(b) + 1):
            cost = 0 if a[i - 1] == b[j - 1] else 1
            cur[j] = min(cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
        prev = cur
    return prev[len(b)]


def _phonetic(word: str) -> str:
    """Sound-alike key: "Tako" = "Taco", "Fil" = "Phil", "Kwik" = "Quick"."""
    s = re.sub(r"[^a-z]", "", word.lower())
    if not s:
        return ""
    s = re.sub(r"ing$", "in", s)  # "rolin" = "rolling"
    for a, b in [
        ("ph", "f"), ("ck", "k"), ("kn", "n"), ("wr", "r"), ("wh", "w"),
        ("gh", "g"), ("sch", "sk"), ("tch", "X"), ("sh", "X"), ("ch", "X"),
        ("th", "0"), ("dg", "j"),
    ]:
        s = s.replace(a, b)
    s = re.sub(r"c(?=[eiy])", "s", s)
    for a, b in [("c", "k"), ("q", "k"), ("x", "ks"), ("z", "s"), ("v", "f"), ("d", "t")]:
        s = s.replace(a, b)
    first = s[0]
    rest = re.sub(r"[aeiouyhw]", "", s[1:])
    out = [first]
    last = first
    for ch in rest:
        if ch != last:
            out.append(ch)
        last = ch
    return "".join(out)
