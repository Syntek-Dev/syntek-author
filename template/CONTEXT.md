# CONTEXT.md — <%PROJECT_SLUG%>/

<: if DOC_TYPE == 'theology' :>The working repository for a Christian non-fiction book by <%AUTHOR_NAME%>.
<: elif DOC_TYPE == 'fiction' :>The working repository for a novel by <%AUTHOR_NAME%>.
<: else :>The working repository for the business, legal and client documents of <%TRADING_NAME%>.
<: endif :>The deliverable is finished prose, not code: every file in a `src/` folder (except
`how-to/src/`, the template's guide) is part of the work or the evidence and planning behind it.
The brief lives in `.claude/CLAUDE.md`, and the settings every skill reads (the audience, the
reader test, where things are kept) in `.claude/rules/syntek-author/00-project.md`, not here; the
rules live beside it in `.claude/rules/syntek-author/`. This file is orientation only.

## Directory Tree

```text
<%PROJECT_SLUG%>/
├── .claude/                ← Claude Code: the manual, the template's rules, memory, settings, hooks, skills
│   ├── CLAUDE.md           ← the project brief and where the rules live (read first)
│   ├── MEMORY.md           ← project memory (read second)
│   ├── rules/syntek-author/ ← 00-project.md (this project's settings; yours) and the template's rules (never edit): at launch, but 04 and 09 with the files they cover
│   ├── syntek-author-agents.md ← the bridge every other coding agent reads first
│   ├── syntek-author-permissions.py ← passes settings.json's denies and asks to the other clients
│   ├── syntek-author-dataroot.py ← the data-root resolver: make root and make files-*
│   ├── syntek-author-dataroot.json ← its map of this template's filing folders
│   └── skills/             ← one folder per skill
<: if DOC_TYPE == 'business' and (DATA_PROVIDER | default('google-drive')) == 'google-drive' and (DATA_STORE | default('repo')) == 'repo' :>├── .github/workflows/      ← Google Drive push and pull
<: endif :>├── planning/               ← LAYER (production): outline, <%UNIT_NOUN%> briefs, decision maps, reviews
├── research/               ← LAYER (production): sources, evidence entries, research notes
<: if DOC_TYPE != 'business' :>├── manuscript/             ← LAYER (production): the book, one folder per chapter
<: endif :><: if DOC_TYPE == 'business' :>├── library/                ← LAYER (production): the documents, by family (<% BUSINESS_FAMILIES | join(', ') %>)
<: endif :><: if DOC_TYPE != 'business' :>├── typeset/                ← LAYER (production): the printed book, set in LaTeX from the promoted chapters
<: endif :><: if DOC_TYPE != 'business' and INCLUDE_PROPOSAL :>├── proposal/               ← LAYER (production): <: if DOC_TYPE == 'theology' :>book proposal, endorsements, sample<: else :>query package, submissions, sample<: endif :>
<: endif :><: if DOC_TYPE == 'fiction' :>├── world/                  ← LAYER (production): the story bible<: if DOC_TYPE == 'fiction' and INCLUDE_WORLDBUILDING :>: peoples, cultures, history<: endif :><: if DOC_TYPE == 'fiction' and INCLUDE_CONLANG :>, constructed languages<: endif :>
<: endif :>├── standards/              ← SUPPORTING: style, method, risk, verification<: if INCLUDE_REFERENCES :>, referencing<: endif :><: if DOC_TYPE == 'business' :>, brand<: endif :>
├── tooling/                ← SUPPORTING: the build and its scripts; project.mk holds its build settings, local/ your scripts
├── handoffs/               ← session bridges from the handoff skill; pruned once resumed
├── learning/               ← the teach workspace; nothing here is the work
├── assets/                 ← images and other binaries the work uses
├── how-to/                 ← the user guide from the template (read-only, but src/project/ and workflows/local/, yours)
├── CONTEXT.md              ← this file
├── Makefile                ← the build entry point (make help)
├── README.md               ← the human-facing overview
├── .gitignore              ← what Git never tracks
├── .mcp.json               ← Claude Code's MCP servers: scrapling and code-review-graph (yours; written once)
<: if 'codex' in AGENT_CLIENTS or 'opencode' in AGENT_CLIENTS :>├── AGENTS.md               ← Codex and OpenCode start here (yours; written once)
<: endif :><: if 'gemini-cli' in AGENT_CLIENTS or 'antigravity' in AGENT_CLIENTS :>├── GEMINI.md               ← Gemini CLI and Antigravity start here (yours; written once)
<: endif :><: if AGENT_CLIENTS | length > 0 :>├── .agents/                ← the other clients' discovery folder (no pair; written once)
<: endif :><: if 'antigravity' in AGENT_CLIENTS :>│   ├── mcp_config.json     ← Antigravity's MCP servers (yours; written once)
<: endif :><: if AGENT_CLIENTS | length > 0 :>│   └── skills              ← a link to ../.claude/skills: the one skill tree every client reads
<: endif :><: if 'codex' in AGENT_CLIENTS :>├── .codex/                 ← Codex's project settings (yours; written once)
<: endif :><: if 'gemini-cli' in AGENT_CLIENTS :>├── .gemini/                ← Gemini CLI's project settings (yours; written once)
<: endif :><: if 'opencode' in AGENT_CLIENTS :>├── opencode.json           ← OpenCode's settings: permissions, and any model or local server (yours; written once)
<: endif :>└── .copier-answers.syntek-author.yml ← Copier's record of the answers; never edit by hand
```

## What's here

- **Production layers** — `planning/`, `research/`, <: if DOC_TYPE != 'business' :>`manuscript/`, `typeset/`<: else :>`library/`<: endif :><: if DOC_TYPE != 'business' and INCLUDE_PROPOSAL :>, `proposal/`<: endif :><: if DOC_TYPE == 'fiction' :>, `world/`<: endif :>. Each splits into
  `docs/` (guides: `reference/` from the template, `project/` your own), `src/` (the artefact)
  and `workflows/` (numbered procedures, with `local/` for your own). **The content layer is
  `<%CONTENT_LAYER%>/`; the unit is a <%UNIT_NOUN%>.**<: if DOC_TYPE == 'business' :> Its documents sit in one folder per family,
  `library/src/<family>/`, for the families chosen when the project was generated.<: endif :>
- **Supporting layers** — `standards/` (the rules the prose answers to) and `tooling/` (the
  build, with `local/` for your scripts). Flat, consulted rather than produced inside.
- **Working folders** — `handoffs/`, `learning/` and `assets/`, outside every build.
- **The user guide** — `how-to/`, the template's chapters, guides and procedures; read it, never
  edit it (every update puts it back), but keep your own in `src/project/` and `workflows/local/`.
- **Generated output** — `build/` appears the first time `make` builds anything. It is git-ignored
  and never edited by hand.
- **Settings files** — `.claude/rules/syntek-author/00-project.md` (the brief's settings, paths,
  memory headings, workflow aliases and overrides) and `tooling/project.mk` (build settings). Both
  are yours: written once, never overwritten by an update.
- **Every folder carries a `CONTEXT.md` and a `CLAUDE.md`**<: if AGENT_CLIENTS | length > 0 :>
  (except `.agents/`, the other clients' discovery folder)<: endif :>. Read both
  before working inside a folder.

## Cross-references

- `.claude/CLAUDE.md` — the project brief and the project's own rules; read it first.
- `.claude/rules/syntek-author/00-project.md` — this project's settings; it outranks the
  template's rules.
- `.claude/rules/syntek-author/01-layout-and-routing.md` — the layers, the folder pair, who owns
  which files, and the read order.
- `.claude/rules/syntek-author/03-authorship.md` — how drafting, revision and promotion work.
- `README.md` — the overview for people, including how to build and how to update from the
  template.
- `how-to/src/TEMPLATE-GUIDE/syntek-author/01-overview.md` — where the user guide starts.
