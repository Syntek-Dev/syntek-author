# SCORING.md — teach

How a lesson, a review and a trusted reader's feedback are scored. Read with `SKILL.md` beside
this file, which says when to score (steps 2, 4 and 5), and with the mode file, which adds the
criteria of each family and the reader questions for this kind of project. A score is feedback
on one attempt at one concept: it is never a grade of <%AUTHOR_FIRST_NAME%>, and nothing here is
the real work. These rules govern this template's topics only (`learning/CONTEXT.md`).

## The scale

Every criterion is scored from 0 to 4. The levels mean the same for the lesson and for a reader;
the wording differs only because a recall answer and a piece are judged differently.

| Score | Name | For a recall answer or a new case | For a piece (lesson and reader alike) |
|---|---|---|---|
| 0 | Not yet | Not there, or not attempted | Not there: it cannot be seen in the piece |
| 1 | Emerging | Recognised, but managed only with heavy prompting | Just starting: what it tries is visible, but it does not work yet |
| 2 | Developing | Partly done, or done with support | Getting there: it partly works; several things get in the way |
| 3 | Secure | Done unaided, with small gaps | Working: it works; one or two things snag |
| 4 | Mastered | Done unaided, and carried to a case the lesson never showed | Strong: it works fully; nothing needs changing |

- **`–` means not scored**: a criterion the lesson did not practise, a declined self-score, a
  reader's 'can't say' and a question a reader left blank. Never write `0` for any of these:
  `0` means tried and not yet there.
- **Substance only.** Spelling, typing, punctuation slips and arithmetic form never move a score,
  for the lesson or for a reader (`learning/CLAUDE.md`). A convention counts only where it is the
  concept being practised (for example, a lesson on punctuating dialogue).

## The criteria

| Criterion | What is judged | Scored | By |
|---|---|---|---|
| Recall | The unaided answer to the recall question, on substance | every lesson and review | the lesson |
| Application | The piece actually does the concept | every lesson and review | the lesson and readers |
| House format | The piece takes the shape and conventions of the house source `RESOURCES.md` names | every lesson | the lesson |
| Transfer | The concept carried to a case the lesson did not show | every review, never a first lesson | the lesson |

- **Family criteria.** The mode file names one or two for each family. Score only those the
  lesson practised; the rest are `–`.
- **Reader criteria.** The mode file names questions only a reader can answer well, asked of
  every worked piece and put on every review form. The lesson scores them too, labelled
  `check`: a model is a weak judge of freshness and of effect on a reader, so the reader's score
  is the one that counts.
- **A review** is a recall question on the earlier concept and a short piece that carries it to
  a new case, in `LESSONS/`: it scores Recall, Application and Transfer.

## Scoring an attempt

1. **Recall first, score after.** Score only once the recall answer is given and confirmed or
   corrected, so no score leaks the answer.
2. **Invite a self-score.** Before giving the lesson's scores, ask <%AUTHOR_FIRST_NAME%> to score
   the piece on the same scale. Offer it, never require it.
3. **Score with a reason.** Every score carries one line saying why, pointing at the place in the
   answer or the piece that shows it. A bare number is never given.
4. **No totals.** Never add the scores up, average them, or compare one topic, or one person,
   with another. Each criterion stands alone.

## The review schedule

The Recall and Application scores of a lesson or review set the next-review date.

- **Both 3 or above:** the gap widens one step: one day, three days, seven days, then fourteen
  days, which then repeats.
- **Either 2 or below:** the next review is in one day, the gap starts again from one day, and
  the weak point goes on the topic's re-drill list.
- **Consolidated** means two reviews in a row with Recall, Application, Transfer and every family
  criterion scored at 3 or above. A consolidated concept still comes back mixed into later
  lessons (`SKILL.md`, 'Lesson design'), but it no longer gets reviews of its own.
- **Reader criteria stand apart.** Neither the lesson's `check` scores nor a reader's move the
  schedule or the consolidated rule: a reader never sees the recall. A reader criterion counts as
  consolidated once a returned form scores it 3 or above; until then it is open, which never
  holds a concept back.

## Trusted readers

A trusted reader is someone <%AUTHOR_FIRST_NAME%> chooses to read a practice piece and score it as
a person: a writing group, a colleague, a friend. Their feedback sits beside the lesson's, never
in place of it.

- **Offer, never press.** After a worked piece is built, offer a review form once.
- **Check the piece first.** Before writing a form, confirm the piece holds only invented
  people, places and organisations (a public text the mode file allows, such as a scripture
  passage, may be quoted), and nothing from the real work or entrusted to the author. If it does
  not, say what and stop: no form is written.
- **Write the form, never send it.** Fill in `REVIEW-FORM.md` beside this file and write it to
  `LESSONS/<piece>-review-form.txt`. Say where it is, and that sending it is
  <%AUTHOR_FIRST_NAME%>'s, by whatever means suits the reader. Never contact anyone, and never put
  the lesson's scores, the self-score or the recall on the form: a reader who sees a score scores
  towards it.
- **Record what each question asks.** In the same session, add to the lesson's `PROGRESS.md`
  entry a line naming the form and the criterion each numbered question stands for
  (`Form: LESSONS/<piece>-review-form.txt; Q1 Application, Q2 Originality`), so a reply that
  comes back weeks later can be logged.
- **Log a reply; keep none of it.** When <%AUTHOR_FIRST_NAME%> brings a reply back, ask for the
  answers only, never the message around them. A reader's reply is private correspondence
  (`.claude/rules/syntek-author/06-global-rules.md` Section 10): it is never pasted or saved into
  the topic. Record only the scores, mapped by the form's question line, and one line per score
  summarising its reason in the session's own words, with no quotation, no name and nothing the
  reader said about themselves or anyone else. The reply stays wherever it arrived.
- **Label, never name.** Each reader entry carries a kebab-case label <%AUTHOR_FIRST_NAME%>
  chooses for the reader's role ('writing-group', 'colleague'). If the label offered is a
  person's name, ask for a role instead.
- **Flag a gap.** Where a reader's score and the lesson's differ by 2 or more on any criterion,
  flag it in the entry: the next session opens with it.
- **Neither side wins by default.** Talk a flagged gap through with both reasons side by side;
  <%AUTHOR_FIRST_NAME%> decides what to take from it. Never change a lesson score to match a
  reader's, and never rewrite the piece from a reader's comments unasked.

## Recording in `PROGRESS.md`

Each lesson or review entry carries a scores table under its dated heading. The example below is
invented, and its family row stands for whichever criteria the mode file names.

```markdown
### 14/03/2027 — Review 2: stating a rule and its exception

Recall: answered unaided. Re-drill: an exception stated wider than the rule.
Next review: 21/03/2027 (recall 3, application 3: the gap widens to seven days).
Form: LESSONS/rule-and-exception-review-form.txt; Q1 Application, Q2 <reader criterion>

| Criterion | Self | Lesson | Reason |
|---|---|---|---|
| Recall | – | 3 | Named both halves unaided; missed where the exception stops |
| Application | 2 | 3 | The exception is bounded, but one clause reaches past it |
| Transfer | – | 2 | Needed a prompt to carry it to the new case |
| <family criterion> | 2 | 3 | The same clause |
| <reader criterion> | – | 2 (check) | Reason in one line |
```

A reply gets an entry of its own, so nothing already written changes:

```markdown
### 18/03/2027 — Reader feedback: rule-and-exception (colleague)

| Criterion | Lesson | Reader | Reader's reason, summarised | Gap |
|---|---|---|---|---|
| Application | 3 | 3 | Clear on what is covered | |
| <reader criterion> | 2 (check) | 4 | Could act on it at once | flagged: opens the next session |
```

The topic's `PROGRESS.md` also keeps, at its top, the re-drill list and which concepts are
consolidated, so a fresh session can resume from it alone.
