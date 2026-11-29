@./CONTEXT.md

# CLAUDE.md — tooling/local/

Read order: `.claude/CLAUDE.md` → `.claude/MEMORY.md` → `tooling/CONTEXT.md` →
`tooling/CLAUDE.md` → this folder's `CONTEXT.md` (imported above) → this file.

## Purpose (one line)

Hold the author's own scripts and notes, apart from the template's machinery.

## How to work here

- **Routing:** a script the author wants for this project alone goes here; a change to the
  template's machinery belongs in `tooling/` itself, through the author's decision.
- **Model:** **Opus** for writing or changing a script; the mechanical tier for running one and
  reporting what it printed (`.claude/rules/syntek-author/05-model-allocation.md`).
- **Concrete steps to add a script:**
  1. Confirm with the author what it does, what it reads and what it writes.
  2. Write it as `snake_case.py`, with a usage docstring and exit codes (0 done, 1 problems
     found, 2 usage or file error); standard library and the `PYTHON_MIN` refusal are the house
     shape, but the author chooses.
  3. Run it as `python3 tooling/local/<script>.py` and show the author the output.
  4. Where the author wants it in `make`, add its target at the end of `tooling/project.mk`.
- **Definition of done:** the script ran on a real file, its output was read, and the author has
  agreed it.

## Guardrails

- **Only on the author's word.** The seed allow runs a script here without a prompt, so never
  write a script here and run it in the same turn unasked.
- **Never read what git ignores.** A script here follows
  `.claude/rules/syntek-author/06-global-rules.md` Section 12 like any other.
- **Never make the template depend on it.** No template script, `make` target in the `Makefile`
  or audit may read a file here.
- **Author-owned.** `copier update` never touches a file here, and refreshes this pair only
  while the author has not changed it.

## Output & naming

- **Hand-written:** every file here.
- **Names:** `snake_case.py` for scripts; a note sits beside its script as kebab-case `.md`.
