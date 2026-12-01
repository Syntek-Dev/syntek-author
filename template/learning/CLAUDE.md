@./CONTEXT.md

# CLAUDE.md — learning/

Read order: `.claude/CLAUDE.md` → `.claude/MEMORY.md` → this folder's `CONTEXT.md`
(the topic layout, imported above) → this file → the topic's `MISSION.md` and `PROGRESS.md`.

## Purpose (one line)

A safe practice workspace where a skill is built across sessions without touching the real work.

## How to work here

- **Routing:** for this template's topics, the `teach` skill owns the session's shape; a topic
  another template keeps (in its folder, or named on its `Template:` line) follows that
  template's teaching skill and rules, and this file's steps do not apply. Load whatever skill or
  standard is being practised, so the practice happens in the real house format.
- **Model:** **Opus**: pitching a lesson at the right level is judgement, and pitching it wrong
  wastes the session.
- **Concrete steps:** find the topic where it stands (`learning/CONTEXT.md`) → read its
  `MISSION.md` and `PROGRESS.md` → choose the one next lesson at the edge of the current level →
  put the primary source and the house standard in `RESOURCES.md` → teach, then ask for an
  unaided recall answer → have <%AUTHOR_FIRST_NAME%> build a worked piece in `LESSONS/` → score
  the attempt (`.claude/skills/teach/SCORING.md`) and offer a review form for a trusted reader →
  log the lesson, the recall result, the scores and the next-review date they set in
  `PROGRESS.md`.
- **Definition of done:** `PROGRESS.md` holds a dated entry with a recall result, its scores and
  a next-review date (a session that only logs a reader's reply: its reader entry), a worked piece sits in `LESSONS/`, and nothing outside the topic's folder has changed but
  a `Template:` line <%AUTHOR_FIRST_NAME%> named when asked (with the topic's H1, in a new
  `MISSION.md`, where the topic had none).

## Guardrails

- **The rest of the repository is read-only during a lesson.** Read the real work freely as
  reference; write only inside the topic's folder.
- **Never move a topic, and never touch another template's.** A topic stays where it was begun.
  Another template's folder, and a topic whose `Template:` line names another template, follow
  that template's rules; the one exception is the `Template:` line <%AUTHOR_FIRST_NAME%> names
  when asked whose a topic is, written with the topic's H1 in a new `MISSION.md` where it has
  none.
- **Invented people, places and organisations only.** Never practise on a live client matter, a
  real person's story or real figures.
- **Recall is assessed on substance, never on spelling or arithmetic form.** An answer that is
  right in substance is right; reflect the correct form back naturally, and never comment on how
  an answer was written.
- **A score is about the attempt, never the person.** Every score carries its reason; nothing is
  totalled, averaged or compared across topics.
- **Never send a review form or contact a reader.** Write the form; sending it is
  <%AUTHOR_FIRST_NAME%>'s. A reader's reply is private correspondence: log only its scores and a
  summary of each reason, never the reply, a quotation or who sent it. The lesson's scores never
  appear on a form.
- **Recall before re-reading.** Effortful recall builds the skill; re-reading only feels like it.
  Wait for the answer before confirming it.
- **One concept per lesson**, pitched just beyond what can already be done alone. A lesson that
  cannot be attempted is wasted, and one already mastered is a re-read.
- **Cite the primary source.** Never teach from memory; if a source is not to hand, say so.
- **Practice never graduates into the work.** A practice piece that turns out well is a reason to
  write the real one properly through the authoring loop, never to promote the practice.
- **Never prune this folder.** The review schedule depends on its history.

## Output & naming

- **Hand-written:** practice material only, inside the topic's folder: `learning/<topic>/`, or
  `learning/syntek-author/<topic>/` while another template's answers file stands at the project
  root.
- Topic folders are kebab-case and never a template's name; each holds `MISSION.md` (with its
  `Template:` line), `RESOURCES.md`, `PROGRESS.md` and `LESSONS/`; worked pieces in `LESSONS/`
  take descriptive kebab-case names and carry **no version number**, so none is ever mistaken for
  a real draft. A review form is `LESSONS/<piece>-review-form.txt`; a reader's reply is never
  saved, and its entry in `PROGRESS.md` is labelled by the reader's role, never a name.
