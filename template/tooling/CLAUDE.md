@./CONTEXT.md

# CLAUDE.md — tooling/

Read order: `.claude/CLAUDE.md` → `.claude/MEMORY.md` → this folder's `CONTEXT.md` (imported
above) → this file → the `Makefile` at the repository root.

## Purpose (one line)

Keep the build machinery small, dependable and run through `make`, so a proof is one command and
a broken build says exactly what broke.

## How to work here

- **Routing:** `build` runs the proof targets and reads the result;<: if INCLUDE_REFERENCES :>
  `add-reference` changes the reference database (never by hand);<: endif :> `promote-section`
  runs `provenance.py ratio --write` at promotion; `learn-voice` reads `make provenance`;
  `make compare` is run when the author asks how a section changed, and its PDF is read before
  it is reported.<: if DOC_TYPE != 'business' :>
  `typeset` runs `make tex`, `make tex-check` and `make print` for the printed book.<: endif :><: if DOC_TYPE == 'business' :>
  `promote-section` runs `make section-check` before it writes the ledger.<: endif :><: if DOC_TYPE == 'fiction' and INCLUDE_CONLANG :>
  `add-word`, `build-language` and `design-script` validate with `make lexicon`, `make derive`,
  `make coverage`, `make font` and `make script-sample`.<: endif :>
- **Model:** the mechanical tier for running a build and reporting what it printed; **Opus** for
  any change to a script, the filter, the schema or the LaTeX
  (`.claude/rules/syntek-author/05-model-allocation.md`).
- **Concrete steps (running a build):**
  1. Run the target through `make`; never call Pandoc, XeLaTeX<: if INCLUDE_REFERENCES :>, `sqlite3`<: endif :> or a
     script by hand, because the targets encode the file selection, the filter and the exclusions.
  2. Read the file list the target echoes, and confirm it is what the author meant.
  3. Open the output in `build/` and read it before reporting it built.
- **Concrete steps (a project setting):** a logo folder, a typeface, an extra open-item mark<: if DOC_TYPE == 'business' :>, a
  Word converter or an issuing status<: endif :> is a line in `tooling/project.mk`, the project's own file,
  never a change to the `Makefile`; confirm it with the author, then run the target it affects.
- **Concrete steps (changing the machinery):** describe the change and why to the author first;
  keep every script standard-library only<: if DOC_TYPE == 'fiction' and INCLUDE_CONLANG :> (`font.py` alone declares one dependency, inline,
  and runs with `uv run`)<: endif :>; run the target on a real file before and after, and any
  `--self-test` the script has.
- **Definition of done:** the target ran cleanly, the output was read, and nothing under `build/`
  was edited by hand.

## Guardrails

- **Minimalism is a feature.** No new dependency, server, database or framework without the
  author's decision; a script that needs a package is a script that breaks on the next machine.
- **Never edit `build/`.** Everything there is generated and overwritten on the next run; the
  `Makefile` writes `build/.gitignore` so none of it is committed.
- **Do not defeat the exclusions.** `CONTEXT.md`, `CLAUDE.md`, `README.md` and anything under a
  `drafts/` folder never build: governance is not prose, and an unpromoted draft must never reach
  an editor. `make compare` reads no draft: it prints the ledger's record for the author and for
  disclosure, and its PDF is never issued, committed or synced.
- **Never read what git ignores.** Every scan filters its files through `git check-ignore`,
  because ignored folders hold credentials and local-only material. When `make flags` or
  `make lint` reports files 'Not read', never grep, cat or open them to make up the difference:
  they are ignored on purpose, and the report says so.
- **One filter for every output.** Every Pandoc run passes through `tooling/pandoc/house.lua`; a
  build that skips it renders the author's marks as plain text.
- **Fail loudly.** A script that cannot do its job exits non-zero with a message that names the
  file and the fix; it never writes a partial or lossy output.
- **An old Python stops the build, and says so.** When a target or script prints that it did NOT
  run because this Python is too old, give the author that message as printed, with its request
  to upgrade; never lower `PYTHON_MIN` or run a script some other way to get past it.<: if INCLUDE_REFERENCES :>
- **Commit the database and its dump together**, after every change (`make dump`).<: endif :>

## Output & naming

- **Hand-written:** every file here; the scripts carry a usage docstring and exit codes
  (0 done, 1 problems found, 2 usage or file error). `project.mk` is the project's own, seeded
  once, and `local/` is the author's; every other file here is template-owned and updated by
  `copier update`.
- **Generated (never hand-edit):** everything under `build/`, named after the scope or file with
  `/` replaced by `__` (the comparison after its unit: `build/compare/<unit>.pdf`)<: if INCLUDE_REFERENCES :>; the text dump `references.dump.sql`, written by `make dump`<: endif :>.
- New template scripts: `snake_case.py`, standard library only, each with a `make` target that lists
  `python-check` first among its prerequisites, and each with the `PYTHON_MIN` refusal the other
  scripts carry, before anything an older Python cannot run, the whole file kept to Python 3.8's
  grammar so an older Python reaches it. A script of the author's own goes in `local/` instead,
  its target, if any, at the end of `tooling/project.mk` (`local/CLAUDE.md`).
