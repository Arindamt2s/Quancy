"""AI Guide commands inside a Tobacco inspection - Python port of
TobaccoVoiceCommands.dart.

Examples
  question 5 yes . 5 no . number 7 n a . question 24 B yes . B no
  question 1 routine inspection . question 2 tobacco shop
  question 1 other walk in check . question 26 remove 50 dollar fine
  question 27 John Smith (text question)
  all yes (every unanswered YES/NO in this section)
  next . previous . go to signage . final submit . establishment
  time in now . time out now . person in charge John Smith . owner Mary
  what's left . progress . read question 5 . preview pdf . submit . stop

The view model ``vm`` is any object with these members (same as the Dart
TobaccoInspectionViewModel, in snake_case):

  step, is_saved, sections, current_section, section_index, numbers (dict id->int),
  overall_progress (.answered, .total), go_to_step(step), next_section(),
  previous_section(), select_section(i), item_by_number(n) -> (.item, .section_index),
  answer_value(item_id), text_for(item_id), unanswered_in(section) -> [str],
  is_answered(item), set_answer_exact(item, value), set_option(item, option, bool),
  set_text_now(item_id, text), validate_for_submit() -> [str],
  on_voice_save_establishment (callable -> error str or None, or None),
  on_voice_set_field (callable(field, value), or None)

Items: id, name, kind (TobaccoItemKind), has_na, active_children,
item_label, is_other_option. Sections: name, active_items.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from enum import Enum
from typing import Any, Iterable, Optional

# Step numbers (same as TobaccoInspectionViewModel.step*)
STEP_ESTABLISHMENT = 0
STEP_FORM = 1
STEP_FINAL = 2
STEP_EMAIL = 3

# Answer values stored by the app (TobaccoInspectionAnswerModel.yes/no/na).
# Change these if your database uses other strings.
ANSWER_YES = "YES"
ANSWER_NO = "NO"
ANSWER_NA = "NA"


class TobaccoItemKind(Enum):
    YES_NO = "yesNo"
    CHECKBOXES = "checkboxes"
    TEXT = "text"
    PRODUCT_GROUPS = "productGroups"


class TobaccoVoiceAction(Enum):
    """What the screen must do after speaking the reply."""

    NONE = "none"
    PREVIEW_PDF = "previewPdf"
    SUBMIT = "submit"
    CLOSE_PANEL = "closePanel"


@dataclass
class TobaccoVoiceResult:
    say: str
    action: TobaccoVoiceAction = TobaccoVoiceAction.NONE
    keep_listening: bool = True


HELP = (
    "You can say question 5 yes, 24 B no, or question 1 routine inspection. "
    "Say all yes to answer the rest of this section with yes. "
    "Say next, previous, or go to a section like signage. "
    "On the first tab say time in now, person in charge and a name, then next. "
    "Say what is left, progress, preview PDF, or submit."
)


class TobaccoVoiceCommands:
    help = HELP

    def __init__(self, vm: Any) -> None:
        self.vm = vm

    def handle(self, raw: str) -> TobaccoVoiceResult:
        vm = self.vm
        t = _normalize(raw)
        if not t:
            return TobaccoVoiceResult("Sorry, I didn't hear that.")

        if re.match(r"^(help|what can i say|commands?)$", t):
            return TobaccoVoiceResult(HELP)
        if re.match(r"^(stop|close|that s all|thats all|done|goodbye|bye)$", t):
            return TobaccoVoiceResult(
                "Okay. Tap AI Guide whenever you need me.",
                action=TobaccoVoiceAction.CLOSE_PANEL,
                keep_listening=False,
            )

        # ---- Steps ----
        if re.search(r"\b(final submit|final tab|signatures?)\b", t) and not t.startswith(
            "question"
        ):
            return self._to_step(STEP_FINAL)
        if re.search(r"\b(inspection form|questions|checklist)\b", t) and not re.search(
            r"\d", t
        ):
            return self._to_step(STEP_FORM)
        if re.search(r"\bestablishment\b", t) and "name" not in t:
            return self._to_step(STEP_ESTABLISHMENT)
        if re.search(r"\b(preview |open |show )?(the )?(pdf|email)\b", t):
            if not vm.is_saved:
                return TobaccoVoiceResult("Save the Establishment tab first.")
            return TobaccoVoiceResult(
                "Opening the PDF.",
                action=TobaccoVoiceAction.PREVIEW_PDF,
                keep_listening=False,
            )
        if re.match(r"^(submit|submit (the |my |this )?inspection|send it)$", t):
            problems = vm.validate_for_submit()
            if problems:
                return TobaccoVoiceResult(" ".join(problems))
            return TobaccoVoiceResult(
                "Submitting the inspection.",
                action=TobaccoVoiceAction.SUBMIT,
                keep_listening=False,
            )

        # ---- Establishment tab ----
        if vm.step == STEP_ESTABLISHMENT:
            r = self._establishment(t)
            if r is not None:
                return r

        # ---- Next / previous ----
        if re.match(r"^(next|next section|continue|go next|save and next)$", t):
            return self._next()
        if re.match(r"^(previous|back|go back|previous section)$", t):
            return self._previous()

        # Nothing below works before the inspection is saved.
        if not vm.is_saved:
            return TobaccoVoiceResult("Fill in the Establishment tab first, then say next.")

        # ---- Progress ----
        if re.search(r"\b(what s left|whats left|remaining|unanswered|left to answer)\b", t):
            return self._whats_left()
        if re.search(r"\b(progress|how many)\b", t):
            p = vm.overall_progress
            return TobaccoVoiceResult(f"{p.answered} of {p.total} questions are answered.")

        # ---- Read a question ----
        read = re.match(r"^(read|repeat|what is) (question |number )?(\d+)$", t)
        if read:
            return self._read(int(read.group(3)))

        # ---- All yes / no / na in this section ----
        all_ = re.match(r"^(mark |answer |set )?all (yes|no|na)$", t)
        if all_:
            return self._all(all_.group(2))

        # ---- Section by name ----
        sec = self._section_from_text(t)
        if sec is not None:
            vm.go_to_step(STEP_FORM)
            vm.select_section(sec)
            return TobaccoVoiceResult(f"{vm.sections[sec].name} is open.")

        # ---- Answers ----
        ans = self._answer(t)
        if ans is not None:
            return ans

        return TobaccoVoiceResult("Sorry, I didn't get that. Say question 5 yes, or say help.")

    # ------------------------------------------------------------ steps

    def _to_step(self, step: int) -> TobaccoVoiceResult:
        vm = self.vm
        if step > 0 and not vm.is_saved:
            return TobaccoVoiceResult("Fill in the Establishment tab first, then say next.")
        vm.go_to_step(step)
        names = ["Establishment", "Inspection Form", "Final Submit", "Email"]
        return TobaccoVoiceResult(f"{names[step]} is open.")

    def _next(self) -> TobaccoVoiceResult:
        vm = self.vm
        if vm.step == STEP_ESTABLISHMENT:
            save = vm.on_voice_save_establishment
            if save is None:
                return TobaccoVoiceResult("Tap Next to save.")
            err = save()
            if err is not None:
                return TobaccoVoiceResult(err)
            return TobaccoVoiceResult(
                f"Saved. {self._section_intro()} Say question 1 and your answer."
            )
        if vm.step == STEP_FORM:
            vm.next_section()
            if vm.step == STEP_FINAL:
                return TobaccoVoiceResult("Final Submit is open. Please sign, then say submit.")
            return TobaccoVoiceResult(self._section_intro())
        return TobaccoVoiceResult("This is the last step. Say preview PDF or submit.")

    def _previous(self) -> TobaccoVoiceResult:
        vm = self.vm
        if vm.step == STEP_FINAL:
            vm.go_to_step(STEP_FORM)
            return TobaccoVoiceResult(self._section_intro())
        if vm.step == STEP_FORM:
            vm.previous_section()
            if vm.step == STEP_ESTABLISHMENT:
                return TobaccoVoiceResult("Establishment is open.")
            return TobaccoVoiceResult(self._section_intro())
        return TobaccoVoiceResult("This is the first step.")

    def _section_intro(self) -> str:
        s = self.vm.current_section
        if s is None:
            return ""
        nums = [self.vm.numbers.get(i.id) for i in s.active_items]
        nums = [n for n in nums if n is not None]
        if not nums:
            return f"{s.name} is open."
        first, last = nums[0], nums[-1]
        return f"{s.name}, question {first}." if first == last else f"{s.name}, questions {first} to {last}."

    # ---------------------------------------------------- establishment

    def _establishment(self, t: str) -> Optional[TobaccoVoiceResult]:
        set_ = self.vm.on_voice_set_field
        if set_ is None:
            return None

        if re.match(r"^time in( now)?$", t):
            set_("time_in", "")
            return TobaccoVoiceResult("Time in set to now.")
        if re.match(r"^time out( now)?$", t):
            set_("time_out", "")
            return TobaccoVoiceResult("Time out set to now.")
        if re.match(r"^(inspection )?date (is )?today$", t):
            set_("date_today", "")
            return TobaccoVoiceResult("Inspection date set to today.")

        fields = {
            "person in charge": "person_in_charge",
            "pic": "person_in_charge",
            "contact name": "contact",
            "contact": "contact",
            "owner name": "owner",
            "owner": "owner",
            "telephone": "telephone",
            "phone": "telephone",
            "address": "address",
            "establishment name": "business_name",
            "business name": "business_name",
        }
        for key, field_name in fields.items():
            m = re.match("^" + key + r" (is )?(.+)$", t)
            if m:
                value = _title_case(m.group(2))
                set_(field_name, value)
                return TobaccoVoiceResult(f"{_title_case(key)} set to {value}.")
        return None

    # --------------------------------------------------------- progress

    def _whats_left(self) -> TobaccoVoiceResult:
        vm = self.vm
        s = vm.current_section
        if vm.step == STEP_FORM and s is not None:
            left = list(vm.unanswered_in(s))
            if not left:
                return TobaccoVoiceResult(f"{s.name} is complete. Say next for the next section.")
            more = f" and {len(left) - 12} more" if len(left) > 12 else ""
            return TobaccoVoiceResult(f"In {s.name}, still open: {_join(left[:12])}{more}.")
        open_ = []
        for sec in vm.sections:
            n = len(vm.unanswered_in(sec))
            if n > 0:
                open_.append(f"{sec.name} {n}")
        if not open_:
            return TobaccoVoiceResult("Everything is answered.")
        return TobaccoVoiceResult(f"Unanswered: {_join(open_)}.")

    def _read(self, number: int) -> TobaccoVoiceResult:
        vm = self.vm
        hit = vm.item_by_number(number)
        if hit is None:
            return TobaccoVoiceResult(f"There is no question {number}.")
        item = hit.item
        if item.kind == TobaccoItemKind.YES_NO:
            a = vm.answer_value(item.id)
            state = "Not answered yet." if a is None else f"Answer: {_spoken(a)}."
            return TobaccoVoiceResult(f"Question {number}. {item.name} {state}")
        if item.kind == TobaccoItemKind.CHECKBOXES:
            opts = [c.name for c in item.active_children]
            return TobaccoVoiceResult(f"Question {number}. {item.name} Options: {_join(opts)}.")
        if item.kind == TobaccoItemKind.TEXT:
            v = vm.text_for(item.id) or ""
            state = "Not answered yet." if not v else f"Answer: {v}."
            return TobaccoVoiceResult(f"Question {number}. {item.name} {state}")
        # product groups
        return TobaccoVoiceResult(
            f"Question {number}. {item.name} "
            f"Say {number} and a letter, for example {number} A yes."
        )

    def _all(self, value_word: str) -> TobaccoVoiceResult:
        vm = self.vm
        value = {"yes": ANSWER_YES, "no": ANSWER_NO, "na": ANSWER_NA}[value_word]
        s = vm.current_section
        if vm.step != STEP_FORM or s is None:
            return TobaccoVoiceResult("Open a section of the form first.")
        n = 0

        def apply(i) -> None:
            nonlocal n
            if i.kind != TobaccoItemKind.YES_NO or vm.is_answered(i):
                return
            if value == ANSWER_NA and not i.has_na:
                return
            vm.set_answer_exact(i, value)
            n += 1

        for item in s.active_items:
            if item.kind == TobaccoItemKind.PRODUCT_GROUPS:
                for c in item.active_children:
                    apply(c)
            else:
                apply(item)
        if n == 0:
            return TobaccoVoiceResult("Nothing left to answer that way here.")
        return TobaccoVoiceResult(
            f"Marked {n} {'question' if n == 1 else 'questions'} {_spoken(value)}."
        )

    def _section_from_text(self, t: str) -> Optional[int]:
        m = re.match(r"^(open |go to |show )?(section )?(.+?)( section)?$", t)
        if not m:
            return None
        words = m.group(3)
        if re.search(r"\d", words):
            return None
        for i, sec in enumerate(self.vm.sections):
            name = _normalize(sec.name)
            first = name.split(" ")[0]
            if (
                words == name
                or (len(first) >= 4 and words == first)
                or (len(words) >= 5 and name.startswith(words))
            ):
                return i
        return None

    # ---------------------------------------------------------- answers

    def _answer(self, t: str) -> Optional[TobaccoVoiceResult]:
        vm = self.vm
        # "B yes" - letter of the product question in the open section.
        letter_only = re.match(r"^(?:letter |item )?([a-z]+) (yes|no|na)$", t)
        if letter_only and vm.step == STEP_FORM:
            sec = vm.current_section
            product = None
            if sec is not None:
                product = next(
                    (i for i in sec.active_items if i.kind == TobaccoItemKind.PRODUCT_GROUPS),
                    None,
                )
            letter = _letter(letter_only.group(1))
            if product is not None and letter is not None:
                return self._answer_product(product, letter, letter_only.group(2))

        m = re.match(r"^(?:question |number |item |q )?(\d+) ?(.*)$", t)
        if not m:
            return None
        number = int(m.group(1))
        rest = m.group(2).strip()
        hit = vm.item_by_number(number)
        if hit is None:
            return TobaccoVoiceResult(f"There is no question {number}.")

        # Show where the answer goes.
        if vm.step != STEP_FORM:
            vm.go_to_step(STEP_FORM)
        if vm.section_index != hit.section_index:
            vm.select_section(hit.section_index)

        item = hit.item
        if not rest:
            return self._read(number)

        if item.kind == TobaccoItemKind.YES_NO:
            v = _yes_no(rest)
            if v is None:
                na = " or N A" if item.has_na else ""
                return TobaccoVoiceResult(f"For question {number} say yes, no{na}.")
            if v == ANSWER_NA and not item.has_na:
                return TobaccoVoiceResult(f"Question {number} has only yes or no.")
            vm.set_answer_exact(item, v)
            # "question 1 no store closed" -> also tick the reason.
            extra = ""
            if v == ANSWER_NO and item.active_children:
                reason = _match_option(item, _after_answer_word(rest))
                if reason is not None:
                    vm.set_option(item, reason, True)
                    extra = f", {reason.name}"
                else:
                    extra = f". Reasons: {_join(c.name for c in item.active_children)}"
            return TobaccoVoiceResult(f"Question {number}, {_spoken(v)}{extra}.")

        if item.kind == TobaccoItemKind.PRODUCT_GROUPS:
            parts = rest.split(" ")
            letter = _letter(parts[0])
            if letter is None or len(parts) < 2:
                return TobaccoVoiceResult(
                    f"Say {number}, a letter and yes or no. For example {number} A yes."
                )
            return self._answer_product(item, letter, " ".join(parts[1:]), number=number)

        if item.kind == TobaccoItemKind.CHECKBOXES:
            remove = bool(re.match(r"^(remove|uncheck|clear|untick|delete) ", rest))
            words = re.sub(r"^\w+ ", "", rest, count=1) if remove else rest
            opt = _match_option(item, words)
            if opt is None:
                return TobaccoVoiceResult(
                    f"Options are {_join(c.name for c in item.active_children)}."
                )
            vm.set_option(item, opt, not remove)
            if not remove and opt.is_other_option:
                other = _after_other(words)
                if other:
                    vm.set_text_now(item.id, _sentence(other))
                    return TobaccoVoiceResult(f"Question {number}, other: {other}.")
                return TobaccoVoiceResult(
                    f"Question {number}, other checked. "
                    f"Say question {number} other and the details."
                )
            return TobaccoVoiceResult(
                f"{'Removed' if remove else 'Checked'} {opt.name} for question {number}."
            )

        # text
        value = _title_case(re.sub(r"^is ", "", rest, count=1))
        vm.set_text_now(item.id, value)
        return TobaccoVoiceResult(f"Question {number}, {value}.")

    def _answer_product(
        self, product, letter: str, answer_words: str, number: Optional[int] = None
    ) -> TobaccoVoiceResult:
        n = number if number is not None else self.vm.numbers.get(product.id)
        child = next(
            (c for c in product.active_children if (c.item_label or "").upper() == letter),
            None,
        )
        if child is None:
            return TobaccoVoiceResult(f"Question {n} has no letter {letter}.")
        v = _yes_no(answer_words)
        if v is None or (v == ANSWER_NA and not child.has_na):
            return TobaccoVoiceResult(f"For {n} {letter} say yes or no.")
        self.vm.set_answer_exact(child, v)
        return TobaccoVoiceResult(f"{n} {letter}, {child.name}, {_spoken(v)}.")


# ---------------------------------------------------------- parsing


def _match_option(parent, words: str):
    """Best option for the spoken words ("other" matches the Other option)."""
    w = words.strip()
    if not w:
        return None
    options = list(parent.active_children)
    if re.match(r"^other\b", w):
        return next((o for o in options if o.is_other_option), None)
    tokens = [x for x in w.split(" ") if x and x not in {"a", "an", "the", "of", "and"}]
    if not tokens:
        return None

    best = None
    best_score = 0
    for o in options:
        name = _normalize(o.name)
        if name == w:
            return o
        name_words = name.split(" ")
        score = sum(
            1
            for tk in tokens
            if any(nw.startswith(tk) or (tk.startswith(nw) and len(nw) >= 3) for nw in name_words)
        )
        if score > best_score:
            best = o
            best_score = score
    # Need at least half the spoken words to match.
    return best if best_score * 2 >= len(tokens) else None


def _yes_no(words: str) -> Optional[str]:
    w = f" {words} "
    if re.search(r" (n a|na|n slash a|not applicable|non applicable) ", w):
        return ANSWER_NA
    if re.search(r" (yes|yeah|yep|yup|yah|affirmative|correct) ", w):
        return ANSWER_YES
    if re.search(r" (no|nope|negative|not) ", w):
        return ANSWER_NO
    return None


def _after_answer_word(rest: str) -> str:
    return re.sub(r"^(no|nope|negative|not)\b ?", "", rest, count=1).strip()


def _after_other(words: str) -> str:
    return re.sub(r"^other\b ?", "", words, count=1).strip()


_LETTER_SOUNDS = {
    "a": "A", "eh": "A", "b": "B", "be": "B", "bee": "B", "c": "C",
    "see": "C", "sea": "C", "d": "D", "dee": "D", "e": "E", "f": "F",
    "eff": "F", "g": "G", "gee": "G", "h": "H", "i": "I", "eye": "I",
    "j": "J", "jay": "J", "k": "K", "kay": "K", "l": "L", "el": "L",
    "m": "M", "em": "M", "n": "N", "en": "N", "o": "O", "oh": "O",
    "p": "P", "pee": "P", "q": "Q", "cue": "Q", "queue": "Q", "r": "R",
    "are": "R", "s": "S", "es": "S", "t": "T", "tee": "T", "tea": "T",
    "u": "U", "you": "U", "v": "V", "vee": "V", "w": "W", "x": "X",
    "ex": "X",
}


def _letter(word: str) -> Optional[str]:
    """Spoken letter -> "A".."X" (speech often writes "be", "see", "are" ...)."""
    return _LETTER_SOUNDS.get(word)


def _spoken(v: str) -> str:
    if v == ANSWER_NA:
        return "N A"
    return "yes" if v == ANSWER_YES else "no"


def _join(items: Iterable[str]) -> str:
    lst = list(items)
    if len(lst) <= 1:
        return "".join(lst)
    return f"{', '.join(lst[:-1])} and {lst[-1]}"


def _title_case(s: str) -> str:
    return " ".join(w[0].upper() + w[1:] for w in s.split(" ") if w)


def _sentence(s: str) -> str:
    return s if not s else s[0].upper() + s[1:]


_UNITS = {
    "zero": 0, "one": 1, "two": 2, "to": 2, "too": 2, "three": 3,
    "four": 4, "for": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
    "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13,
    "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17,
    "eighteen": 18, "nineteen": 19,
}
_TENS = {"twenty": 20, "thirty": 30, "forty": 40}


def _normalize(s: str) -> str:
    """Lower-case, no punctuation, "24b" -> "24 b", number words -> digits
    (only right after "question" / "number" so "for" etc. stay words)."""
    t = s.lower().replace("n/a", " na ")
    t = re.sub(r"[^a-z0-9 ]", " ", t)
    t = re.sub(r"(\d)([a-z])\b", r"\1 \2", t)
    t = re.sub(r"\b(please|can you|could you|the answer is|answer)\b", " ", t)
    t = re.sub(r"\s+", " ", t).strip()

    # "question twenty four yes" -> "question 24 yes"
    def repl(m: re.Match) -> str:
        w1, w2 = m.group(2), m.group(3)
        tens = _TENS.get(w1)
        if tens is not None:
            u = _UNITS.get(w2) if w2 is not None else None
            if u is not None and 0 < u < 10:
                return f"{m.group(1)} {tens + u}"
            return f"{m.group(1)} {tens}" + ("" if w2 is None else f" {w2}")
        u = _UNITS.get(w1)
        if u is not None:
            return f"{m.group(1)} {u}" + ("" if w2 is None else f" {w2}")
        return m.group(0)

    return re.sub(r"\b(question|number|q) ([a-z]+)(?: ([a-z]+))?", repl, t)
