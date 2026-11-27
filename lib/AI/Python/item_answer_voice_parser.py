"""Voice -> Inspection Form answers and comments (pure Python, no dependencies).

Python port of ItemAnswerVoiceParser.dart.

The parser is forgiving: it fixes words the speech engine mis-heard,
understands self-corrections, remembers the last questions you talked
about, and checks numbers against the form.

RESULTS
  "question 1 IN"                         -> 1 IN
  "question no 4 OUT with R"              -> 4 OUT + R
  "question 4 OUT corrected on site"      -> 4 OUT + COS
  "question 7 COS" / "question 7 R"       -> OUT + COS / OUT + R
  "question 3 not observed" / "NO"        -> NO
  "question 5 N/A" / "not applicable"     -> NA

MANY QUESTIONS
  "questions 1 2 3 4 5 6 7 8 IN"          -> 1-8 IN
  "question 12345678 IN"                  -> 1-8 IN (glued digits)
  "questions 1 to 8 IN", "1-8 IN", "1 through 8 IN"
  "question 1 IN 2 OUT with R 3 NA"
  "items 1 2 5 7 IN OUT NO NA"            -> paired in order (1 IN, 2 OUT ...)
  "questions 1 to 10 IN except 4 and 7"   -> 4 and 7 untouched
  "questions 1 to 10 IN but 4 OUT with R" -> 1-10 IN, 4 OUT + R
  "all IN", "all questions in this section NA"
  "remaining NA" / "rest IN" / "all unanswered NO"
  "question 4 OUT, all others IN"

MIS-HEARD / LOOSE SPEECH (examples)
  "kwestion 4 owt with our"               -> 4 OUT + R
  "item for out with are"                 -> 4 OUT + R
  "cushion 3 not observe"                 -> 3 NO
  "question 5 and a"                      -> 5 NA
  "question 2 cause"                      -> 2 OUT + COS
  "questions 1 to 10 IN accept 4"         -> "accept" read as "except"
  "the fourth question IN"                -> 4 IN
  "question 4 IN, sorry, OUT"             -> 4 OUT  (self-correction)
  "question 4 IN, no, OUT"                -> 4 OUT
  "question 4 sorry 5 IN"                 -> 5 IN   (wrong number fixed)
  "question forty IN" (form has 14)       -> 14 IN
  "OUT with R" right after "question 4"   -> 4 OUT + R (see VoiceItemMemory)

COMMENTS (text keeps the inspector's words)
  "question 1 comment test1"
  "item 1 set commend test1"              -> "commend" read as "comment"
  "question 1 set comment to hand sink blocked"
  "add a comment for question 5: no soap at hand sink"
  "question 4 OUT with R comment no thermometer"
  "question 4 append comment owner informed"
  "clear comment for question 4" / "question 4 remove comment"
  "question 4 comment" ... (AI asks) ... "no soap" -> comment for 4

QUESTIONS ABOUT AN ITEM
  "what is question 4", "read question 4", "status of question 4"

CLEAR
  "clear question 6", "remove R from question 4", "clear it"
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from enum import Enum
from typing import Iterable, List, Optional, Sequence, Set


# =====================================================================
#  Public data types
# =====================================================================


class VoiceItemAction(Enum):
    SET = "set"
    CLEAR = "clear"
    REMOVE_FLAGS = "removeFlags"


class VoiceCommentMode(Enum):
    SET = "set"
    APPEND = "append"
    CLEAR = "clear"


@dataclass(frozen=True)
class VoiceItemAnswer:
    """One answer for one question."""

    number: int
    action: VoiceItemAction
    result: Optional[str] = None  # IN / OUT / NO / NA (only for SET)
    cos: bool = False  # corrected on site (for REMOVE_FLAGS: remove it)
    repeat: bool = False  # repeat (for REMOVE_FLAGS: remove it)

    def __str__(self) -> str:
        res = self.result if self.result is not None else "null"
        return (
            f"Q{self.number} {self.action.value} {res}"
            + ("+COS" if self.cos else "")
            + ("+R" if self.repeat else "")
        )


@dataclass(frozen=True)
class VoiceItemComment:
    number: int
    text: str
    mode: VoiceCommentMode

    def __str__(self) -> str:
        return f'Q{self.number} comment {self.mode.value} "{self.text}"'


@dataclass
class VoiceItemContext:
    """What the screen knows, so the parser can understand "all",
    "remaining", "this section", glued digits, follow-ups and numbers that
    are not on the form."""

    all_numbers: List[int]
    answered: Set[int] = field(default_factory=set)
    section_numbers: List[int] = field(default_factory=list)
    # Questions talked about in the previous command ("OUT with R", "clear it")
    recent_numbers: List[int] = field(default_factory=list)
    # The AI just asked "What should the comment for question 4 say?"
    awaiting_comment_for: List[int] = field(default_factory=list)

    @property
    def max_number(self) -> int:
        return max(self.all_numbers) if self.all_numbers else 0


@dataclass
class VoiceItemParseResult:
    answers: List[VoiceItemAnswer]
    comments: List[VoiceItemComment]
    query_numbers: List[int]  # "what is question 4" -> [4]
    missing_result: List[int]  # numbers spoken without a result / comment
    warnings: List[str]  # full sentences to say back
    comment_needed: List[int] = field(default_factory=list)
    # Guesses made from mis-heard words ('I heard "owt" as OUT.')
    assumptions: List[str] = field(default_factory=list)

    @property
    def is_empty(self) -> bool:
        return not (
            self.answers
            or self.comments
            or self.query_numbers
            or self.missing_result
            or self.warnings
            or self.comment_needed
        )

    @property
    def touched_numbers(self) -> List[int]:
        s = {a.number for a in self.answers}
        s.update(c.number for c in self.comments)
        s.update(self.query_numbers)
        s.update(self.missing_result)
        s.update(self.comment_needed)
        return sorted(s)


class VoiceItemMemory:
    """Keep one of these on the inspection screen so follow-ups work::

        memory = VoiceItemMemory()
        result = ItemAnswerVoiceParser.parse(
            text,
            context=memory.context(all_numbers=..., answered=..., section_numbers=...),
        )
        memory.remember(result)
    """

    def __init__(self) -> None:
        self.recent: List[int] = []
        self.awaiting_comment: List[int] = []

    def context(
        self,
        all_numbers: Sequence[int],
        answered: Optional[Set[int]] = None,
        section_numbers: Optional[Sequence[int]] = None,
    ) -> VoiceItemContext:
        return VoiceItemContext(
            all_numbers=list(all_numbers),
            answered=set(answered or ()),
            section_numbers=list(section_numbers or ()),
            recent_numbers=list(self.recent),
            awaiting_comment_for=list(self.awaiting_comment),
        )

    def remember(self, result: Optional[VoiceItemParseResult]) -> None:
        """Call after every parse. None (not about questions) keeps memory."""
        if result is None:
            return
        touched = result.touched_numbers
        if touched:
            self.recent = list(touched)
        self.awaiting_comment = list(result.comment_needed)

    def clear(self) -> None:
        """Call when the inspection screen closes or the form changes."""
        self.recent = []
        self.awaiting_comment = []


# =====================================================================
#  Vocabulary
# =====================================================================

_SCOPE_ALL = "all"
_SCOPE_UNANSWERED = "unanswered"

_QUESTION_WORDS = {
    "question", "questions", "item", "items", "q", "number", "numbers", "serial",
}
_RANGE_WORDS = {"to", "through", "thru", "till", "until", "upto"}
_EXCEPT_WORDS = {"except", "excluding", "exclude", "besides", "apart", "without"}
_CLEAR_WORDS = {
    "clear", "remove", "reset", "unselect", "deselect", "erase", "delete",
    "unmark", "uncheck",
}
_QUERY_WORDS = {
    "what", "whats", "read", "tell", "status", "check", "show", "which",
    "how", "many", "count",
}
# "question 4 IN sorry OUT" - the next word replaces what came before.
_CORRECTION_WORDS = {
    "sorry", "actually", "mean", "wait", "correction", "oops", "rather",
}
_SCOPE_WORDS = {
    "all": _SCOPE_ALL,
    "every": _SCOPE_ALL,
    "everything": _SCOPE_ALL,
    "other": _SCOPE_ALL,
    "others": _SCOPE_ALL,
    "remaining": _SCOPE_UNANSWERED,
    "rest": _SCOPE_UNANSWERED,
    "unanswered": _SCOPE_UNANSWERED,
    "unmarked": _SCOPE_UNANSWERED,
    "pending": _SCOPE_UNANSWERED,
}
_CODE_WORDS = {
    # IN
    "in": "IN", "inn": "IN", "incompliance": "IN",
    # OUT
    "out": "OUT", "outs": "OUT", "outofcompliance": "OUT",
    # NO (not observed)
    "no": "NO", "notobserved": "NO",
    # NA (not applicable)
    "na": "NA", "nah": "NA", "naa": "NA", "notapplicable": "NA",
    # COS (corrected on site)
    "cos": "COS", "coz": "COS", "kos": "COS", "corrected": "COS",
    "correctedonsite": "COS",
    # R (repeat). "are" / "our" are only read as R where R makes sense.
    "r": "R", "repeat": "R", "repeated": "R", "repeating": "R", "repeats": "R",
}

# Words the speech engine produces instead of a result. Only used right
# after a question number (or after OUT / "with" for COS and R).
_OUT_LIKE = {
    "owt", "aut", "outt", "ought", "aout", "oud", "owed", "outed", "doubt",
    "shout", "oat", "ott", "auto", "ouch", "outa", "outta", "pout", "gout",
}
_IN_LIKE = {"en", "enn", "yin", "ing", "inh", "ein", "ian", "inc", "inne", "ins"}
_NO_LIKE = {"know", "noh", "knoe", "nope", "noo", "gno", "knew", "nor", "noe"}
_NA_LIKE = {
    "nay", "neigh", "nae", "ena", "enay", "inna", "ina", "nha", "enna",
    "nan", "any", "nia",
}
_COS_LIKE = {
    "cause", "because", "cost", "coast", "cosh", "koss", "chaos", "kaos",
    "course", "cose", "kose", "cuz", "cus", "cs", "coss", "close", "cross",
    "cos", "coz", "kaz", "cas",
}
_R_LIKE = {
    "are", "our", "ar", "arr", "hour", "or", "art", "aar", "err", "ah",
    "her", "hr", "rr", "report", "repeater", "reap", "repeal", "hours",
    "ours", "arh",
}

# Mis-heard command words -> the word that was meant.
_MISHEARD_WORDS = {
    "accept": "except", "expect": "except", "exempt": "except",
    "excep": "except", "exept": "except", "axcept": "except",
    "true": "through", "threw": "through", "thro": "through",
    "ol": "all", "awl": "all", "aul": "all", "oll": "all",
    "everyone": "all", "everybody": "all",
    "remain": "remaining", "remainder": "remaining", "remainin": "remaining",
    "unanswer": "unanswered", "unanswerd": "unanswered",
    "sections": "section",
}

# Longer words checked by spelling distance.
_FUZZY_TARGETS = [
    "except", "remaining", "unanswered", "through", "repeat", "corrected",
    "question", "questions", "section", "everything",
]

# Harmless words: never guessed as something else.
_SOFT_WORDS = {
    "with", "and", "plus", "also", "then", "the", "a", "an", "it", "its",
    "is", "as", "be", "been", "should", "would", "will", "please", "ok",
    "okay", "set", "mark", "marked", "make", "change", "put", "select",
    "selected", "tick", "choose", "pick", "give", "enter", "from", "of",
    "on", "this", "that", "these", "those", "them", "they", "one", "ones",
    "same", "both", "for", "i", "me", "my", "you", "we", "just", "so",
    "yes", "yeah", "s", "th", "st", "nd", "rd", "answer", "answers",
    "result", "results", "at", "by", "in", "into", "instead", "now", "go",
    "let", "lets", "us", "do", "want", "need", "can", "could", "hey",
    "quincy", "thanks", "thank", "up", "down", "here", "there",
}

_UNITS = {
    "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
    "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11,
    "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15,
    "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19,
}
_TENS = {
    "twenty": 20, "thirty": 30, "forty": 40, "fourty": 40, "fifty": 50,
    "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90,
}
_ORDINALS = {
    "first": 1, "second": 2, "third": 3, "fourth": 4, "forth": 4,
    "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8, "ninth": 9,
    "tenth": 10, "eleventh": 11, "twelfth": 12, "thirteenth": 13,
    "fourteenth": 14, "fifteenth": 15, "sixteenth": 16, "seventeenth": 17,
    "eighteenth": 18, "nineteenth": 19, "twentieth": 20, "thirtieth": 30,
    "fortieth": 40, "fiftieth": 50,
}
# Speech-to-text homophones, only used right after "question"/"item".
_HOMOPHONES = {
    "to": 2, "too": 2, "for": 4, "fore": 4, "won": 1, "ate": 8, "tree": 3,
    "free": 3, "fife": 5, "sicks": 6, "nein": 9,
}
# "twenty for" -> 24 ("to" / "too" left out: "twenty to thirty").
_TENS_HOMOPHONES = {
    "for": 4, "fore": 4, "won": 1, "ate": 8, "tree": 3, "free": 3,
}

# ---------------- Smart fix (raw text, before anything else) -----------

_QUESTION_MISHEARD = {
    "quest": "question", "questin": "question", "qestion": "question",
    "quesion": "question", "quetion": "question", "questoin": "question",
    "kwestion": "question", "kweschun": "question", "kwestin": "question",
    "westion": "question", "cushion": "question", "caution": "question",
    "quiz": "question", "cue": "question", "queue": "question",
    "kyu": "question", "ques": "question", "qn": "question",
    "que": "question", "questionnaire": "question", "kushan": "question",
    "atom": "item", "adam": "item", "idem": "item", "itam": "item",
    "iten": "item", "itme": "item", "itum": "item", "eitem": "item",
    "aitem": "item", "autumn": "item", "idam": "item", "itemm": "item",
    "atoms": "items", "idems": "items",
}
_EXACT_QUESTION = {"question", "questions", "item", "items", "q"}
_EXACT_COMMENT = {
    "comment", "comments", "note", "notes", "remark", "remarks",
    "commant", "coment", "comnent", "commend",
}
_COMMENT_MISHEARD = {
    "commends", "comet", "comets", "commit", "commits", "command",
    "commands", "common", "cement", "comma", "commas", "kament", "kommen",
    "comin", "commen", "commented", "commenting", "commentary", "komment",
    "camment", "cumment", "kommand", "commant", "commint", "comand",
}
_NOT_COMMENT = {
    "content", "contents", "connect", "connects", "correct", "current",
    "comply", "compliance", "compliant", "commission", "complete",
    "comment", "compost",
}
_COMMENT_VERBS = {
    "add", "set", "write", "put", "make", "give", "enter", "type",
    "update", "change", "clear", "remove", "delete", "erase", "append",
    "the", "a", "an", "my", "new", "also",
}

_WORD_RE = re.compile(r"[A-Za-z][A-Za-z']*")

_NUMBER_AHEAD = re.compile(
    r"^\s*(?:no\.?\s*|number\s*|num\.?\s*|#\s*)?"
    r"(?:\d|(?:zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven"
    r"|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen"
    r"|nineteen|twenty|thirty|forty|fourty|fifty|sixty|seventy|eighty"
    r"|ninety|for|fore|won|ate|tree|free|first|second|third|fourth"
    r"|forth|fifth)\b)",
    re.I,
)
_NUMBER_NEAR = re.compile(
    r"\d|\b(?:questions?|items?|q|one|two|three|four|five|six|seven|eight"
    r"|nine|ten|eleven|twelve|twenty|thirty|forty)\b",
    re.I,
)
_FOR_QUESTION_AHEAD = re.compile(
    r"^\s*(?:for|on|to|in|of|at|from)\s+(?:questions?|items?|q)\b", re.I
)

_PHRASE_FIXES = [
    (
        re.compile(
            r"\b(?:not|note|nod|knot|no)\s+(?:observ\w*|obse\w*|obzerv\w*"
            r"|deserved|reserved)",
            re.I,
        ),
        "not observed",
    ),
    (
        re.compile(
            r"\b(?:not|non|none|nod|knot|note)[\s-]*(?:a?pp?li\w*|aplica\w*)", re.I
        ),
        "not applicable",
    ),
    (re.compile(r"\binapplicable\b", re.I), "not applicable"),
    (
        re.compile(
            r"\bcorrect(?:ed|ion|ive|s)?(?:\s+it)?\s+(?:on|at|in)\s*(?:the\s+)?"
            r"(?:site|sight|cite|side|spot|sit|set)\b",
            re.I,
        ),
        "corrected on site",
    ),
    (re.compile(r"\bcorrect(?:ed)?\s+onsite\b", re.I), "corrected on site"),
    (
        re.compile(r"\b(?:see|sea|c)[\s.]*(?:oh|o)[\s.]*(?:es|ess|s)\b\.?", re.I),
        "COS",
    ),
    (
        re.compile(
            r"\b(?:re\s+peat\w*|repit|ripit|ripeat|repeet|repete|ri\s+peat)\b", re.I
        ),
        "repeat",
    ),
]

# ---------------- Comment patterns ----------------

_NUM_WORD = (
    r"(?:\d+|(?:twenty|thirty|forty|fourty|fifty|sixty|seventy|eighty|ninety)"
    r"(?:[\s-]+(?:one|two|three|four|five|six|seven|eight|nine))?"
    r"|zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve"
    r"|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen"
    r"|won|ate)"
)
_Q_PREFIX = r"(?:questions?|items?|q)\s*(?:no\.?\s*|number\s*|num\.?\s*|#\s*)?"

# Start of "question 5" - used to cut the sentence into clauses.
_Q_MARKER = re.compile(r"\b" + _Q_PREFIX + _NUM_WORD + r"\b", re.I)

_COMMENT_KW = re.compile(
    r"\b(?:comments?|commant|coment|comnent|commend|notes?|remarks?)\b", re.I
)

# "add a comment for question 5 ..." -> "question 5 [clear] comment ..."
_COMMENT_FOR = re.compile(
    r"\b(?:(clear|remove|delete|erase|reset)\s+|"
    r"(?:add|set|write|put|make|give|enter|type|update|change)\s+)?"
    r"(?:(?:a|an|the|my)\s+)?"
    r"(comments?|commant|coment|comnent|commend|notes?|remarks?)\s+"
    r"(?:for|on|to|in|of|at|from)\s+"
    r"(" + _Q_PREFIX + _NUM_WORD + r")\b",
    re.I,
)
_CLEAR_BEFORE = re.compile(
    r"\b(?:clear|remove|delete|erase|reset)\b[\s,]*(?:(?:the|a|my)\s+)?$", re.I
)
# Marker word placed after each comment clause (ends a group).
_CLAUSE_BREAK = "qqclausebreak"
_APPEND_BEFORE = re.compile(r"\b(?:append|also|add more|add to)\b", re.I)
_CANCEL_COMMENT = re.compile(
    r"^\W*(?:no|nope|cancel|never\s*mind|nevermind|no comment|skip(?: it)?"
    r"|forget it|nothing|leave it(?: empty| blank)?|stop)\W*$",
    re.I,
)
_MENTIONS_ITEM = re.compile(r"\b(?:questions?|items?|q|comments?|notes?)\b", re.I)
_DIGITS = re.compile(r"[0-9]+")


# =====================================================================
#  Internal helpers / classes
# =====================================================================


def _int(s: str) -> Optional[int]:
    return int(s) if _DIGITS.fullmatch(s) else None


def _dedupe(items: Iterable[str]) -> List[str]:
    return list(dict.fromkeys(items))


class _Code:
    __slots__ = ("result", "cos", "repeat", "last_flag")

    def __init__(self) -> None:
        self.result: Optional[str] = None
        self.cos = False
        self.repeat = False
        self.last_flag: Optional[str] = None


class _Group:
    def __init__(self) -> None:
        self.nums: List[int] = []
        self.excluded: Set[int] = set()
        self.except_nums: List[int] = []
        self.except_mode = False
        self.scope: Optional[str] = None
        self.section_only = False
        # Results in the order spoken ("IN OUT NO NA"); COS / R attach to
        # the result they follow.
        self.codes: List[_Code] = []
        self.clear = False

    def add_result(self, r: str) -> None:
        if self.codes and self.codes[-1].result is None:
            self.codes[-1].result = r  # "question 4 R OUT"
        else:
            c = _Code()
            c.result = r
            self.codes.append(c)

    def add_flag(self, f: str) -> None:
        if not self.codes:
            self.codes.append(_Code())
        c = self.codes[-1]
        if f == "COS":
            c.cos = True
        else:
            c.repeat = True
        c.last_flag = f

    @property
    def has_out(self) -> bool:
        return any(c.result == "OUT" for c in self.codes)

    @property
    def has_code(self) -> bool:
        return bool(self.codes) or self.clear

    @property
    def has_target(self) -> bool:
        return bool(self.nums) or self.scope is not None


@dataclass
class _CommentSplit:
    comments: List[VoiceItemComment]
    remaining: str
    handled_nums: List[int]  # numbers whose comment text is still asked for


# =====================================================================
#  Parser
# =====================================================================


class ItemAnswerVoiceParser:
    """All methods are static: ``ItemAnswerVoiceParser.parse(text, context=ctx)``."""

    @staticmethod
    def mentions_item(text: str) -> bool:
        """True when the sentence talks about a question / item / comment,
        even if mis-heard ("kwestion 4 out")."""
        return bool(_MENTIONS_ITEM.search(_smart_fix(text)))

    @staticmethod
    def parse(
        text: str, context: Optional[VoiceItemContext] = None
    ) -> Optional[VoiceItemParseResult]:
        """Returns None when the sentence is not about questions / comments,
        so other voice commands can handle it."""
        mx = context.max_number if context else 0
        recent = list(context.recent_numbers) if context else []
        warnings: List[str] = []
        assumptions: List[str] = []

        # 0) Fix mis-heard keywords ("kwestion" -> question)
        fixed = _smart_fix(text)

        # 0.5) The AI asked for comment text - this sentence is the comment.
        waiting = list(context.awaiting_comment_for) if context else []
        if waiting:
            reply = _comment_reply(text, fixed, waiting, mx)
            if reply is not None:
                return reply

        # Numbers that are not on the form
        valid_set = set(context.all_numbers) if context else set()
        bad_nums: dict = {}  # ordered set

        def fix_num(n: int) -> Optional[int]:
            if not valid_set or n in valid_set:
                return n
            # "forty" vs "fourteen", "thirty" vs "thirteen" ...
            if 30 <= n <= 90 and n % 10 == 0:
                teen = n // 10 + 10
                if teen in valid_set:
                    assumptions.append(
                        f"I took {n} as {teen}, because there is no question {n}."
                    )
                    return teen
            bad_nums[n] = None
            return None

        def fix_all(nums: Iterable[int]) -> List[int]:
            out = []
            for n in nums:
                v = fix_num(n)
                if v is not None:
                    out.append(v)
            return out

        def all_warnings() -> List[str]:
            out: List[str] = []
            if bad_nums:
                spoken = numbers_spoken(bad_nums)
                verb = "is" if len(bad_nums) == 1 else "are"
                last = f". The last question is {mx}" if mx > 0 else ""
                out.append(
                    f"{spoken[0].upper()}{spoken[1:]} {verb} not on this form{last}."
                )
            out.extend(warnings)
            return _dedupe(out)

        # 1) Comments first - their text must not be read as IN / OUT / NO ...
        split = _extract_comments(fixed, mx, warnings, recent)
        comments: List[VoiceItemComment] = []
        for c in split.comments:
            n = fix_num(c.number)
            if n is not None:
                comments.append(VoiceItemComment(n, c.text, c.mode))
        comment_needed = sorted(set(fix_all(split.handled_nums)))
        comment_nums = {c.number for c in comments} | set(comment_needed)

        # 2) Results
        tokens = _tokens(split.remaining, mx)

        def is_num(j: int) -> bool:
            return 0 <= j < len(tokens) and _int(tokens[j]) is not None

        groups: List[_Group] = []
        orphans: List[_Group] = []  # a result with no question number
        code_tokens: List[str] = []
        cur = _Group()
        range_next = False
        correcting = False
        saw_keyword = bool(split.comments)
        asks_question = False

        def end_except() -> None:
            if cur.except_mode and cur.except_nums:
                cur.excluded.update(cur.except_nums)
                cur.except_nums.clear()
                cur.except_mode = False

        def push() -> None:
            nonlocal cur
            if cur.except_mode:
                cur.excluded.update(cur.except_nums)
                cur.except_nums.clear()
                cur.except_mode = False
            if cur.has_target:
                groups.append(cur)
            elif cur.has_code:
                orphans.append(cur)
            cur = _Group()

        def guess(i: int) -> Optional[str]:
            """A word the speech engine probably got wrong -> the word meant."""
            w = tokens[i]
            prev = tokens[i - 1] if i > 0 else ""
            nxt = tokens[i + 1] if i + 1 < len(tokens) else ""
            at_end = nxt == "" or nxt == _CLAUSE_BREAK
            after_num = is_num(i - 1)
            in_group = bool(cur.nums) and not cur.except_mode
            flag_spot = not cur.except_mode and (
                cur.has_out or prev == "with" or prev == "plus"
            )

            # "question 5 and" / "question 5 not" at the very end
            if after_num and at_end and not cur.has_code:
                if w in ("and", "end", "an", "ann"):
                    return "in"
                if w == "not":
                    return "no"
            if w in _SOFT_WORDS and w not in _R_LIKE:
                return None

            if w in _R_LIKE and (
                flag_spot or (after_num and not cur.has_code and at_end)
            ):
                return "r"
            if w in _COS_LIKE and (in_group or flag_spot):
                return "cos"
            if in_group:
                if w in _OUT_LIKE:
                    return "out"
                if w in _IN_LIKE:
                    return "in"
                if w in _NO_LIKE:
                    return "no"
                if w in _NA_LIKE:
                    return "na"

            canon = _MISHEARD_WORDS.get(w)
            if canon is None and len(w) >= 5 and _int(w) is None:
                best = 99
                for v in _FUZZY_TARGETS:
                    limit = 2 if len(v) >= 8 else 1
                    d = _lev(w, v)
                    if d <= limit and d < best:
                        best = d
                        canon = v
            if canon is None:
                return None
            if canon == "except":
                return "except" if cur.has_target else None
            if canon == "through":
                return "through" if is_num(i - 1) and is_num(i + 1) else None
            if canon in ("question", "questions"):
                return "question" if is_num(i + 1) else None
            if canon == "repeat":
                return "repeat" if (flag_spot or after_num) else None
            if canon == "corrected":
                return "corrected" if (in_group or flag_spot) else None
            if canon == "all":
                ok = nxt in _CODE_WORDS or nxt in _QUESTION_WORDS or nxt == "the"
                return "all" if ok else None
            return canon  # remaining, unanswered, section, everything

        i = -1
        while True:
            i += 1
            if i >= len(tokens):
                break
            w = tokens[i]
            n = _int(w)
            nxt = tokens[i + 1] if i + 1 < len(tokens) else ""

            # ---- Number ----
            if n is not None:
                if cur.except_mode:
                    if range_next and cur.except_nums:
                        _add_range(cur.except_nums, n)
                    else:
                        cur.except_nums.append(n)
                    range_next = False
                    continue
                if range_next and cur.nums:
                    _add_range(cur.nums, n)
                    range_next = False
                    continue
                range_next = False
                # "question 4 sorry 5 IN" -> 5 replaces 4
                if correcting and cur.nums:
                    cur.nums.clear()
                    cur.nums.append(n)
                    cur.excluded.clear()
                    correcting = False
                    continue
                correcting = False
                # Previous group is complete ("3 in | 4 out") -> new one
                if cur.has_code and cur.has_target:
                    push()
                cur.nums.append(n)
                continue

            # ---- "5 and a" / "5 in a" -> NA ----
            if (
                w in ("and", "in", "an", "n")
                and nxt == "a"
                and is_num(i - 1)
                and not cur.has_code
            ):
                tokens[i] = "na"
                tokens[i + 1] = "and"
                i -= 1
                continue

            # ---- "1 to 8" ----
            if w in _RANGE_WORDS:
                lst = cur.except_nums if cur.except_mode else cur.nums
                if (
                    lst
                    and (cur.except_mode or not cur.has_code)
                    and (is_num(i + 1) or nxt in _QUESTION_WORDS)
                ):
                    range_next = True
                continue

            # ---- "except 4 and 7" / "but 4 OUT" ----
            if w in _EXCEPT_WORDS:
                if cur.has_target:
                    cur.except_mode = True
                continue
            if w == "but":
                if cur.has_target and (
                    is_num(i + 1) or nxt == "not" or nxt in _QUESTION_WORDS
                ):
                    cur.except_mode = True
                continue

            # ---- "sorry", "actually", "I mean" ----
            if w in _CORRECTION_WORDS:
                correcting = True
                range_next = False
                continue

            # ---- "all" / "remaining" ----
            scope = _SCOPE_WORDS.get(w)
            if scope is not None:
                if cur.except_mode:
                    continue
                if cur.has_code and cur.has_target:
                    push()
                if not cur.nums:
                    cur.scope = scope
                    saw_keyword = True
                continue
            if w in ("section", "sections", "tab", "page"):
                cur.section_only = True
                continue

            if w == _CLAUSE_BREAK:
                range_next = False
                correcting = False
                push()
                continue

            if w in _QUESTION_WORDS:
                saw_keyword = True
                end_except()  # "... except 4, question 5 OUT"
                continue

            if w in _QUERY_WORDS:
                asks_question = True
                continue

            if w in _CLEAR_WORDS:
                if cur.has_code and cur.has_target:
                    push()
                cur.clear = True
                continue

            code = _CODE_WORDS.get(w)
            if code is not None:
                # "question no 4" -> "no" means "number", not NO.
                if (
                    w == "no"
                    and is_num(i + 1)
                    and not cur.except_mode
                    and (not cur.nums or cur.has_code)
                ):
                    saw_keyword = True
                    continue

                # "question 4 IN, no, OUT" -> "no" corrects the answer
                if (
                    w == "no"
                    and cur.codes
                    and len(cur.codes) >= len(cur.nums)
                    and nxt in _CODE_WORDS
                    and nxt != "no"
                ):
                    correcting = True
                    continue

                # "1 to 10 IN but 4 OUT" -> 4 leaves this group and gets OUT
                if cur.except_mode:
                    if cur.except_nums:
                        moved = list(cur.except_nums)
                        cur.excluded.update(moved)
                        cur.except_nums.clear()
                        cur.except_mode = False
                        groups.append(cur)
                        cur = _Group()
                        cur.nums.extend(moved)
                    else:
                        cur.except_mode = False

                range_next = False
                code_tokens.append(w)
                if code in ("COS", "R"):
                    if correcting and cur.codes:
                        cur.codes[-1].cos = False
                        cur.codes[-1].repeat = False
                    cur.add_flag(code)
                else:
                    if correcting:
                        cur.codes.clear()
                    cur.add_result(code)
                correcting = False
                continue

            # ---- A word the speech engine probably got wrong ----
            g = guess(i)
            if g is not None and g != w:
                meant = _CODE_WORDS.get(g)
                if meant is not None:
                    assumptions.append(f'I heard "{w}" as {_code_spoken(meant)}.')
                tokens[i] = g
                i -= 1  # handle the corrected word
                continue
            # anything else ("select", "mark", "with", "please") is ignored
        push()

        # Numbers must exist on the form ("forty" -> 14 when there is no 40)
        for g in groups:
            g.nums[:] = fix_all(g.nums)
        groups = [g for g in groups if g.has_target]

        # ---- "OUT with R" with no number -> the questions just talked about
        if orphans:
            # A lone "no" is usually an answer to a yes/no question, not NO.
            only_no = bool(code_tokens) and all(t == "no" for t in code_tokens)
            if (
                not groups
                and recent
                and not only_no
                and not asks_question
                and _looks_like_command(tokens)
            ):
                for o in orphans:
                    o.nums.extend(recent)
                    groups.append(o)
            elif saw_keyword and not asks_question:
                for o in orphans:
                    label = "cleared" if o.clear else _code_label(o.codes[-1])
                    warnings.append(
                        f"Which question should be {label}? "
                        f"Say, for example, question 4 {label}."
                    )

        any_code = any(g.has_code for g in groups)

        # ---- "what is question 4" ----
        if asks_question and not any_code:
            q = sorted({n for g in groups for n in g.nums})
            if q or comments:
                return VoiceItemParseResult(
                    answers=[],
                    comments=comments,
                    query_numbers=q,
                    missing_result=[],
                    warnings=all_warnings(),
                    comment_needed=comment_needed,
                    assumptions=_dedupe(assumptions),
                )

        if (
            not groups
            and not comments
            and not comment_needed
            and not warnings
            and not bad_nums
        ):
            return None
        if (
            not saw_keyword
            and not any_code
            and not comments
            and not warnings
            and not bad_nums
        ):
            return None  # just numbers, not for us

        # Numbers said explicitly with a result ("question 4 OUT, all others IN")
        explicit = {
            n
            for g in groups
            if g.has_code and g.scope is None
            for n in g.nums
            if n not in g.excluded
        }

        answers: List[VoiceItemAnswer] = []
        missing: List[int] = []

        for g in groups:
            if not g.has_code:
                missing.extend(n for n in g.nums if n not in g.excluded)
                continue

            # ---- Which questions ----
            if g.scope is None:
                targets = [n for n in g.nums if n not in g.excluded]
            else:
                if context is None:
                    warnings.append("I can't use all or remaining here.")
                    continue
                base = context.section_numbers if g.section_only else context.all_numbers
                targets = [
                    n
                    for n in base
                    if n not in g.excluded
                    and n not in explicit
                    and (g.scope != _SCOPE_UNANSWERED or n not in context.answered)
                ]
                if not targets:
                    if g.scope == _SCOPE_UNANSWERED:
                        where = " in this section" if g.section_only else ""
                        warnings.append(f"There are no unanswered questions{where}.")
                    else:
                        warnings.append("There are no questions to change.")
                    continue
            if not targets:
                continue

            # ---- clear / remove ----
            if g.clear:
                flags_only = (
                    bool(g.codes)
                    and all(c.result is None for c in g.codes)
                    and any(c.cos or c.repeat for c in g.codes)
                )
                cos = any(c.cos for c in g.codes)
                repeat = any(c.repeat for c in g.codes)
                for n in targets:
                    answers.append(
                        VoiceItemAnswer(
                            number=n,
                            action=VoiceItemAction.REMOVE_FLAGS
                            if flags_only
                            else VoiceItemAction.CLEAR,
                            cos=flags_only and cos,
                            repeat=flags_only and repeat,
                        )
                    )
                continue

            # ---- "items 1 2 5 7 IN OUT NO NA" -> one answer each, in order
            if len(g.codes) > 1 and g.scope is None and len(g.codes) == len(targets):
                for k, t in enumerate(targets):
                    r = _resolve(g.codes[k], [t], warnings)
                    answers.append(
                        VoiceItemAnswer(t, VoiceItemAction.SET, r[0], r[1], r[2])
                    )
                continue

            if len(g.codes) > 1 and len(targets) > 1:
                warnings.append(
                    f"I heard {len(g.codes)} answers for {len(targets)} questions, "
                    f"so I used {_code_label(g.codes[-1])} for all of them."
                )

            r = _resolve(g.codes[-1], targets, warnings)
            for t in targets:
                answers.append(VoiceItemAnswer(t, VoiceItemAction.SET, r[0], r[1], r[2]))

        # A number that only got a comment is not "missing a result"
        missing = [n for n in missing if n not in comment_nums]

        result = VoiceItemParseResult(
            answers=answers,
            comments=comments,
            query_numbers=[],
            missing_result=sorted(set(missing)),
            warnings=all_warnings(),
            comment_needed=comment_needed,
            assumptions=_dedupe(assumptions),
        )
        return None if result.is_empty else result

    # Expose helper as a static method too.
    @staticmethod
    def numbers_spoken(nums: Iterable[int]) -> str:
        return numbers_spoken(nums)


# =====================================================================
#  Module-level helpers
# =====================================================================


def numbers_spoken(nums: Iterable[int]) -> str:
    """[1,2,3,4,7] -> "questions 1 to 4 and 7"."""
    s = sorted(set(nums))
    if not s:
        return ""
    parts: List[str] = []
    start = prev = s[0]

    def flush() -> None:
        if prev - start >= 2:
            parts.append(f"{start} to {prev}")
        elif prev == start:
            parts.append(f"{start}")
        else:
            parts.append(f"{start}")
            parts.append(f"{prev}")

    for n in s[1:]:
        if n == prev + 1:
            prev = n
            continue
        flush()
        start = prev = n
    flush()

    label = "question" if len(s) == 1 else "questions"
    joined = parts[0] if len(parts) == 1 else ", ".join(parts[:-1]) + " and " + parts[-1]
    return f"{label} {joined}"


# ---------------- Results helpers ----------------


def _resolve(c: _Code, targets: List[int], warnings: List[str]):
    """Returns (result, cos, repeat)."""
    result = c.result
    cos = c.cos
    repeat = c.repeat

    # COS and R can't both be on -> keep the one said last
    if cos and repeat:
        if c.last_flag == "COS":
            repeat = False
        else:
            cos = False
        used = "corrected on site" if cos else "repeat"
        warnings.append(f"COS and R can't both be selected, so I used {used}.")

    # "question 4 COS" -> OUT + COS
    if (cos or repeat) and result is None:
        result = "OUT"

    # "question 4 IN with COS" -> COS / R only go with OUT
    if (cos or repeat) and result != "OUT":
        warnings.append(
            "Corrected on site and repeat only go with OUT, "
            f"so I left them off for {numbers_spoken(targets)}."
        )
        cos = False
        repeat = False
    return (result or "OUT", cos, repeat)


def _code_spoken(code: str) -> str:
    return {
        "NO": "not observed",
        "NA": "not applicable",
        "COS": "corrected on site",
        "R": "repeat",
    }.get(code, code)


def _code_label(c: _Code) -> str:
    base = _code_spoken(c.result or "OUT")
    if c.cos:
        return f"{base}, corrected on site"
    if c.repeat:
        return f"{base} with repeat"
    return base


def _looks_like_command(tokens: List[str]) -> bool:
    """Every word is a result / filler / number - "OUT with R", "clear it"."""
    has_action = False
    for t in tokens:
        if t in _CODE_WORDS or t in _SCOPE_WORDS or t in _CLEAR_WORDS:
            has_action = True
            continue
        if (
            t in _SOFT_WORDS
            or t in _CORRECTION_WORDS
            or t in _QUESTION_WORDS
            or t in _RANGE_WORDS
            or t in _EXCEPT_WORDS
            or t == "but"
            or t == "section"
            or t == _CLAUSE_BREAK
            or _int(t) is not None
        ):
            continue
        return False
    return has_action


# ---------------- Smart fix ----------------


def _smart_fix(raw: str) -> str:
    """Fixes mis-heard keywords in the raw sentence. Comment text after a
    comment keyword is left as spoken."""
    t = raw
    for rx, val in _PHRASE_FIXES:
        t = rx.sub(lambda _m, v=val: v, t)

    words = list(_WORD_RE.finditer(t))
    out: List[str] = []
    last = 0
    in_body = False

    for k, m in enumerate(words):
        w = m.group(0).lower().replace("'s", "").replace("'", "")
        number_next = bool(_NUMBER_AHEAD.match(t[m.end():]))
        rep: Optional[str] = None

        if w in _EXACT_QUESTION:
            if number_next:
                in_body = False  # next clause starts
        elif number_next and _sounds_like_question(w) is not None:
            rep = _sounds_like_question(w)
            in_body = False
        elif not in_body:
            if w in _EXACT_COMMENT:
                in_body = True
            elif _sounds_like_comment(w) and _comment_guard(t, words, k):
                rep = "comment"
                in_body = True

        if rep is not None:
            out.append(t[last:m.start()])
            out.append(rep)
            last = m.end()
    out.append(t[last:])
    return "".join(out)


def _sounds_like_question(w: str) -> Optional[str]:
    known = _QUESTION_MISHEARD.get(w)
    if known is not None:
        return known
    if (
        5 <= len(w) <= 11
        and w[0] in "qkcw"
        and (_lev(w, "question") <= 2 or _lev(w, "questions") <= 2)
    ):
        return "question"
    if 3 <= len(w) <= 6:
        if _lev(w, "item") <= 1 and w != "its":
            return "item"
        if _lev(w, "items") <= 1:
            return "items"
    return None


def _sounds_like_comment(w: str) -> bool:
    if w in _NOT_COMMENT:
        return False
    if w in _COMMENT_MISHEARD:
        return True
    return len(w) >= 5 and w[0] in ("c", "k") and _lev(w, "comment") <= 2


def _comment_guard(t: str, words: List[re.Match], k: int) -> bool:
    """A comment-like word only counts as "comment" near a question number,
    after "add / set / clear ...", or before "for question N"."""
    frm = words[k - 5].start() if k >= 5 else 0
    if _NUMBER_NEAR.search(t[frm:words[k].start()]):
        return True
    prev_w = words[k - 1].group(0).lower() if k > 0 else ""
    if prev_w in _COMMENT_VERBS:
        return True
    return bool(_FOR_QUESTION_AHEAD.match(t[words[k].end():]))


def _lev(a: str, b: str) -> int:
    """Spelling distance (number of letters to change)."""
    if a == b:
        return 0
    if not a:
        return len(b)
    if not b:
        return len(a)
    if abs(len(a) - len(b)) > 3:
        return 99
    prev = list(range(len(b) + 1))
    for i in range(1, len(a) + 1):
        row = [i] + [0] * len(b)
        for j in range(1, len(b) + 1):
            cost = 0 if a[i - 1] == b[j - 1] else 1
            row[j] = min(prev[j] + 1, row[j - 1] + 1, prev[j - 1] + cost)
        prev = row
    return prev[len(b)]


# ---------------- Comments ----------------


def _comment_reply(
    raw: str, fixed: str, waiting: List[int], mx: int
) -> Optional[VoiceItemParseResult]:
    """The AI asked "What should the comment for question 4 say?" and this
    sentence is the answer. None when it is a normal command."""
    if _Q_MARKER.search(fixed) or _COMMENT_KW.search(fixed):
        return None
    if _CANCEL_COMMENT.search(raw):
        return VoiceItemParseResult(
            answers=[],
            comments=[],
            query_numbers=[],
            missing_result=[],
            warnings=["Okay, I did not add a comment."],
        )
    toks = _tokens(fixed, mx)
    if not toks or _looks_like_command(toks):
        return None
    body = _clean_comment(raw)
    if not body:
        return None
    return VoiceItemParseResult(
        answers=[],
        comments=[VoiceItemComment(n, body, VoiceCommentMode.SET) for n in waiting],
        query_numbers=[],
        missing_result=[],
        warnings=[],
    )


def _extract_comments(
    raw: str, mx: int, warnings: List[str], recent: List[int]
) -> _CommentSplit:
    # "add a comment for question 5: ..." -> "question 5 comment ..."
    text = _COMMENT_FOR.sub(
        lambda m: f" {m.group(3)} {m.group(1) or ''} {m.group(2)} ", raw, count=1
    )

    if not _COMMENT_KW.search(text):
        return _CommentSplit([], text, [])

    # Cut into clauses at every "question N"
    starts = [m.start() for m in _Q_MARKER.finditer(text) if m.start() > 0]
    bounds = [0] + starts + [len(text)]

    comments: List[VoiceItemComment] = []
    handled: dict = {}  # ordered set
    remaining: List[str] = []
    last_nums = list(recent)  # "comment no soap" -> last question

    for k in range(len(bounds) - 1):
        clause = text[bounds[k]:bounds[k + 1]]
        kw = _COMMENT_KW.search(clause)

        if kw is None:
            remaining.append(f" {clause}")
            n = _numbers_in(clause, mx)
            if n:
                last_nums = n
            continue

        before = clause[:kw.start()]
        after = clause[kw.end():]

        mode = VoiceCommentMode.SET
        clear_m = _CLEAR_BEFORE.search(before)
        if clear_m is not None:
            mode = VoiceCommentMode.CLEAR
            before = before[:clear_m.start()]
        elif _APPEND_BEFORE.search(before):
            mode = VoiceCommentMode.APPEND
            before = _APPEND_BEFORE.sub(" ", before)

        nums = _numbers_in(before, mx)
        if not nums:
            nums = last_nums  # "question 4 OUT. Comment no soap"
        else:
            last_nums = nums

        # Results said before the comment, then a break so these numbers
        # don't join the next clause.
        remaining.append(f" {before} {_CLAUSE_BREAK} ")

        body = "" if mode == VoiceCommentMode.CLEAR else _clean_comment(after)

        if not nums:
            warnings.append(
                "Which question is that comment for? "
                "Say, for example, question 4 comment followed by your text."
            )
            continue
        if mode != VoiceCommentMode.CLEAR and not body:
            for n in nums:
                handled[n] = None
            warnings.append(f"What should the comment for {numbers_spoken(nums)} say?")
            continue
        for n in nums:
            comments.append(VoiceItemComment(n, body, mode))

    return _CommentSplit(comments, "".join(remaining), list(handled))


_LEAD_RE = re.compile(
    r"^(?:is|as|was|says|saying|that|reads|should be|to be|set to|to|"
    r"equals?|with|of|for it)\b[\s:;,\-–—]*",
    re.I,
)
_THANKS_RE = re.compile(r"[\s,;:.]*\b(?:please|thank you|thanks)\W*$", re.I)


def _clean_comment(s: str) -> str:
    """"is hand sink blocked, please." -> "Hand sink blocked"."""
    t = s.strip()
    t = re.sub(r"^[\s:;,=\-–—]+", "", t, count=1)
    for _ in range(2):
        t = _LEAD_RE.sub("", t, count=1)
    t = _THANKS_RE.sub("", t, count=1)
    t = re.sub(r"[\s,;:.]+$", "", t, count=1).strip()
    if not t:
        return t
    return t[0].upper() + t[1:]


def _numbers_in(text: str, mx: int) -> List[int]:
    """Numbers (with ranges) in a piece of text."""
    out: List[int] = []
    rng = False
    for w in _tokens(text, mx):
        n = _int(w)
        if n is not None:
            if rng and out:
                _add_range(out, n)
            else:
                out.append(n)
            rng = False
        elif w in _RANGE_WORDS and out:
            rng = True
    return out


def _add_range(lst: List[int], to: int) -> None:
    frm = lst[-1]
    if to > frm and to - frm <= 100:
        lst.extend(range(frm + 1, to + 1))
    else:
        lst.append(to)


# ---------------- Tokens ----------------


def _tokens(text: str, mx: int) -> List[str]:
    words = [w for w in _normalize(text).split(" ") if w]
    digits = _numbers_to_digits(words)
    if mx <= 0:
        return digits

    # "12345678" (speech engine glued "1 2 3 ... 8") -> 1 2 3 ... 8
    out: List[str] = []
    for t in digits:
        n = _int(t)
        if n is not None and len(t) >= 2 and n > mx:
            parts = _split_run(t, mx)
            if parts is not None:
                out.extend(str(p) for p in parts)
                continue
        out.append(t)
    return out


def _split_run(s: str, mx: int) -> Optional[List[int]]:
    """Splits glued digits into question numbers that exist on the form:
    "12345678" -> 1..8, "891011" -> 8, 9, 10, 11, "135" -> 1, 3, 5."""
    # 1. Counting up by one ("891011")
    first_len = 1
    while first_len <= 2 and first_len < len(s):
        first = int(s[:first_len])
        if first >= 1:
            seq = [first]
            rest = s[first_len:]
            while rest:
                nxt = str(seq[-1] + 1)
                if not rest.startswith(nxt):
                    break
                seq.append(seq[-1] + 1)
                rest = rest[len(nxt):]
            if not rest and len(seq) > 1 and seq[-1] <= mx:
                return seq
        first_len += 1
    # 2. Single digits ("135"). Not for two digits: "25" on a 20-question
    #    form is more likely a wrong number than "2 5".
    if len(s) >= 3 and "0" not in s:
        d = [int(ch) for ch in s]
        if all(x <= mx for x in d):
            return d
    return None


def _normalize(text: str) -> str:
    t = f" {text.lower()} "

    # "1-8" / "1 – 8" -> "1 to 8"
    t = re.sub(r"(\d+)\s*[-–—]\s*(\d+)", lambda m: f" {m.group(1)} to {m.group(2)} ", t)

    # Written forms the speech engine may produce
    t = re.sub(r"\bn\s*/\s*a\b", " na ", t)
    t = re.sub(r"\bn\.\s*a\b\.?", " na ", t)
    t = re.sub(r"\bc\.\s*o\.\s*s\b\.?", " cos ", t)

    # "question no. 4", "question number 4", "item # 4" -> "question 4"
    t = re.sub(
        r"\b(questions?|items?|q)\s*(numbers?|num|nos?)\b\.?",
        lambda m: f" {m.group(1)} ",
        t,
    )
    t = t.replace("#", " ")

    # Punctuation -> spaces, then split "q1" / "4th" / "1in"
    t = re.sub(r"[^a-z0-9]+", " ", t)
    t = re.sub(r"([a-z])(\d)", r"\1 \2", t)
    t = re.sub(r"(\d)([a-z])", r"\1 \2", t)

    # Phrases -> single unambiguous tokens
    t = re.sub(r"\b(not|non) (applicable|applied)\b", " notapplicable ", t)
    t = re.sub(r"\bn a\b", " na ", t)
    t = re.sub(r"\bc o s\b", " cos ", t)
    t = re.sub(r"\bnot observed?\b", " notobserved ", t)
    t = re.sub(
        r"\b(not in compliance|out of compliance|non compliant|"
        r"noncompliant|not compliant)\b",
        " outofcompliance ",
        t,
    )
    t = re.sub(r"\b(in compliance|compliant)\b", " incompliance ", t)
    t = re.sub(
        r"\bcorrect(ed|ion|ive)? (it )?(on |at |in )?(the )?"
        r"(site|sight|cite|side|spot|onsite)\b",
        " correctedonsite ",
        t,
    )
    t = re.sub(r"\brepeat(ed)? violations?\b", " repeat ", t)
    t = re.sub(r"\bup to\b", " upto ", t)
    t = re.sub(r"\bapart from\b", " apart ", t)
    t = re.sub(r"\bother than\b", " except ", t)

    return re.sub(r"\s+", " ", t).strip()


def _first_not_none(*vals):
    for v in vals:
        if v is not None:
            return v
    return None


def _numbers_to_digits(words: List[str]) -> List[str]:
    """"twenty one" -> "21", "four" -> "4", "question for" -> "question 4",
    "the fourth question" -> "the 4 question"."""
    out: List[str] = []
    i = 0
    while i < len(words):
        w = words[i]
        nxt = words[i + 1] if i + 1 < len(words) else ""

        tens = _TENS.get(w)
        if tens is not None:
            v = tens
            u = _first_not_none(_UNITS.get(nxt), _ORDINALS.get(nxt), _TENS_HOMOPHONES.get(nxt))
            if u is not None and 0 < u < 10:
                v += u
                i += 1
            out.append(str(v))
            i += 1
            continue

        unit = _UNITS.get(w)
        if unit is not None:
            out.append(str(unit))
            i += 1
            continue

        ord_ = _ORDINALS.get(w)
        if (
            ord_ is not None
            and not (out and out[-1] == "a")  # "wait a second"
            and ((out and out[-1] in _QUESTION_WORDS) or nxt in _QUESTION_WORDS)
        ):
            out.append(str(ord_))
            i += 1
            continue

        h = _HOMOPHONES.get(w)
        if h is not None and out:
            after_question = out[-1] in _QUESTION_WORDS
            after_and = (
                out[-1] == "and"
                and len(out) >= 2
                and _int(out[-2]) is not None
                and w != "to"
                and w != "too"
            )
            if after_question or after_and:
                out.append(str(h))
                i += 1
                continue

        out.append(w)
        i += 1
    return out
