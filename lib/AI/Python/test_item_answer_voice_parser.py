# Run: python -m pytest test_item_answer_voice_parser.py -v
from item_answer_voice_parser import (
    ItemAnswerVoiceParser,
    VoiceItemContext,
    VoiceItemMemory,
)

_FORM = VoiceItemContext(
    all_numbers=list(range(1, 21)),
    answered=set(),
    section_numbers=list(range(1, 9)),
)


def _with_memory(recent=(), awaiting=()):
    return VoiceItemContext(
        all_numbers=_FORM.all_numbers,
        answered=set(),
        section_numbers=_FORM.section_numbers,
        recent_numbers=list(recent),
        awaiting_comment_for=list(awaiting),
    )


def _answers(text, ctx=None):
    r = ItemAnswerVoiceParser.parse(text, context=ctx or _FORM)
    return [str(a) for a in (r.answers if r else [])]


# ---------------- still works ----------------

def test_basic():
    assert _answers("question 1 IN") == ["Q1 set IN"]
    assert _answers("question no 4 OUT with R") == ["Q4 set OUT+R"]
    assert _answers("question 7 COS") == ["Q7 set OUT+COS"]
    assert _answers("question 3 not observed") == ["Q3 set NO"]
    assert _answers("question 5 N/A") == ["Q5 set NA"]


def test_many():
    assert _answers("questions 1 to 3 IN") == ["Q1 set IN", "Q2 set IN", "Q3 set IN"]
    assert _answers("set item 1,2,5,7 IN") == [
        "Q1 set IN", "Q2 set IN", "Q5 set IN", "Q7 set IN"]
    assert _answers("question 1 IN 2 OUT with R 3 NA") == [
        "Q1 set IN", "Q2 set OUT+R", "Q3 set NA"]


# ---------------- mis-heard words ----------------

def test_question_item_misheard():
    assert _answers("kwestion 4 out") == ["Q4 set OUT"]
    assert _answers("cushion 3 not observe") == ["Q3 set NO"]
    assert _answers("idem 2 in") == ["Q2 set IN"]
    assert _answers("item for out with are") == ["Q4 set OUT+R"]


def test_results_misheard():
    assert _answers("question 4 owt with our") == ["Q4 set OUT+R"]
    assert _answers("question 4 are") == ["Q4 set OUT+R"]
    assert _answers("question 2 cause") == ["Q2 set OUT+COS"]
    assert _answers("question 5 and a") == ["Q5 set NA"]
    assert _answers("question 6 know") == ["Q6 set NO"]
    assert _answers("question 4 out corrected on sight") == ["Q4 set OUT+COS"]
    assert _answers("question 4 out see oh es") == ["Q4 set OUT+COS"]


def test_are_in_sentence_is_not_r():
    assert _answers("questions 1 to 3 are in") == ["Q1 set IN", "Q2 set IN", "Q3 set IN"]


def test_except_ordinals_forty():
    assert _answers("questions 1 to 4 IN accept 2") == ["Q1 set IN", "Q3 set IN", "Q4 set IN"]
    assert _answers("the fourth question IN") == ["Q4 set IN"]
    r = ItemAnswerVoiceParser.parse("question forty IN", context=_FORM)
    assert len(r.answers) == 1 and r.answers[0].number == 14
    assert r.assumptions


def test_assumptions_reported():
    r = ItemAnswerVoiceParser.parse("question 4 owt", context=_FORM)
    assert r.assumptions == ['I heard "owt" as OUT.']


# ---------------- smart behaviour ----------------

def test_pairs_answers_in_order():
    assert _answers("items 1 2 5 7 IN OUT NO NA") == [
        "Q1 set IN", "Q2 set OUT", "Q5 set NO", "Q7 set NA"]


def test_self_correction():
    assert _answers("question 4 IN, sorry, OUT") == ["Q4 set OUT"]
    assert _answers("question 4 IN, no, OUT") == ["Q4 set OUT"]
    assert _answers("question 4 sorry 5 IN") == ["Q5 set IN"]
    assert _answers("question 4 OUT with R, no, COS") == ["Q4 set OUT+COS"]


def test_remembers_last_question():
    ctx = _with_memory(recent=[4])
    assert _answers("OUT with R", ctx) == ["Q4 set OUT+R"]
    assert _answers("clear it", ctx) == ["Q4 clear null"]
    # a lone "no" is a yes/no answer, not NO
    assert ItemAnswerVoiceParser.parse("no", context=ctx) is None


def test_number_not_on_form():
    r = ItemAnswerVoiceParser.parse("question 25 IN", context=_FORM)
    assert r.answers == []
    assert "not on this form" in r.warnings[0]


def test_result_without_number_asks():
    r = ItemAnswerVoiceParser.parse("question OUT", context=_FORM)
    assert r.warnings[0].startswith("Which question should be OUT")


# ---------------- comments ----------------

def _one(text, ctx=None):
    r = ItemAnswerVoiceParser.parse(text, context=ctx or _FORM)
    assert len(r.comments) == 1
    return r.comments[0]


def test_misheard_comment_word():
    assert str(_one("item1 set commend test1")) == 'Q1 comment set "Test1"'
    assert _one("question 1 set comet hand sink blocked").text == "Hand sink blocked"
    assert _one("add a note for question 5: no soap").number == 5
    assert _one("kwestion 3 comment wall dirty").number == 3


def test_comment_text_kept():
    r = ItemAnswerVoiceParser.parse(
        "question 4 OUT with R comment no thermometer", context=_FORM)
    assert [str(a) for a in r.answers] == ["Q4 set OUT+R"]
    assert r.comments[0].text == "No thermometer"


def test_asks_for_text_then_takes_next_sentence():
    first = ItemAnswerVoiceParser.parse("question 4 comment", context=_FORM)
    assert first.comment_needed == [4]

    memory = VoiceItemMemory()
    memory.remember(first)
    second = ItemAnswerVoiceParser.parse(
        "no soap at the hand sink",
        context=memory.context(all_numbers=_FORM.all_numbers))
    assert str(second.comments[0]) == 'Q4 comment set "No soap at the hand sink"'

    cancel = ItemAnswerVoiceParser.parse(
        "never mind", context=memory.context(all_numbers=_FORM.all_numbers))
    assert cancel.comments == []


def test_comment_without_number_uses_last_question():
    assert _one("comment owner informed", _with_memory(recent=[6])).number == 6


def test_not_about_questions():
    assert ItemAnswerVoiceParser.parse("open incomplete", context=_FORM) is None
    assert ItemAnswerVoiceParser.parse("how many items are out", context=_FORM) is None
