# CONTEXT.md — tooling/local/

The project's own scripts and their notes, empty at generation. The template writes only this
pair, once, and never writes here again: everything else in the folder is yours, and no `make`
target, template script or audit loads anything from it. An update brings the pair to a project
that lacks it, and refreshes it only while it stands as the template wrote it.

## Directory Tree

```text
tooling/local/
├── CONTEXT.md          ← this file
├── CLAUDE.md           ← operating rules for the project's own scripts
└── <snake_case>.py     ← your scripts, with any notes they need
```

## What's here

- **Your scripts run without a prompt.** The seed allow `Bash(python3 tooling/*.py *)` in
  `.claude/settings.json` also matches `python3 tooling/local/check_names.py --all`, because
  Claude Code's `*` in a Bash rule crosses `/`. Treat a script here as one a session may run
  unasked.
- **Your choice of dependencies.** The template's own scripts are standard-library Python with
  the `PYTHON_MIN` refusal; that rule does not reach this folder, though the house shape (a usage
  docstring, exit codes 0, 1 and 2) still serves.
- **A `make` target, if you want one,** goes at the end of `tooling/project.mk`, the project's own
  file, never in the `Makefile`.
- **Nothing here is the build.** The `Makefile` and every template script read nothing from this
  folder, so a script here can break without breaking a proof.

## Cross-references

- `tooling/CONTEXT.md` — the template's machinery, which this folder sits beside.
- `tooling/project.mk` — where a target for one of these scripts goes.
- `.claude/rules/syntek-author/04-build-pipeline.md` Section 5 — the project's build settings.
