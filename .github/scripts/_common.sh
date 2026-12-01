#!/usr/bin/env bash
#
# _common.sh — the one home for what every syntek-author audit reads. Sourced, never run.
#
#              Seventeen audits ask overlapping questions of the same three inputs: copier.yml
#              (what is gated, what is seeded, which tokens are registered), DESIGN.md (what
#              each variant must ship), and a tree (the template source or a render). When
#              each script carried its own parser they disagreed — about whether
#              `/README.md` and `README.md` name the same seed, about whether
#              `not (DOC_TYPE == 'theology')` and `DOC_TYPE != 'theology'` are the same gate —
#              and an audit that disagrees with its neighbour about the input is two audits
#              that cannot both be right. One reader, one home.
#
#              What lives here:
#                - logging, findings and the self-test harness (SB house shape);
#                - copier.yml readers: list items, registered keys, gated paths, gate negation;
#                - the DESIGN.md catalogue: skills, mode files, gated paths, seeds, examples,
#                  pair-only folders, the spine set;
#                - the two MCP servers of D54 (the shared bytes, pins, tool list, rules, the
#                  install markers) and the data root of D50 (its paths, the guard command);
#                - the start-up budget, the on-demand limit and rules 04 and 09's globs of D59;
#                - a reader for a rendered tree's answers file, and a gate evaluator;
#                - the rendering helpers (snapshot a working tree, render with Copier) and the
#                  minimal fixture template the integration self-tests run against.
#
#              The catalogue is DESIGN.md transcribed. When DESIGN.md changes, this file
#              changes in the same commit; every audit that reads it then moves together.
#
#              Nothing here writes to the repository. Fixtures and snapshots go to mktemp.
#              Sourcing it unsets SYNTEK_DATA_ROOT, so no audit reaches a real data root.
#              It also hides the machine's global and system git configuration (CI's
#              runner has no global file, and its system file is hidden too), and pins
#              UV_PYTHON to python3 where it is unset (CI sets it). It refuses to run, with
#              one message saying why, on a python3 or a UV_PYTHON older than SA_PYTHON_MIN.
#
# Requirements: bash 4+, git 2.32+, grep, awk, sed; python3 SA_PYTHON_MIN or later. rsync and
#               uvx only for the rendering helpers.

# This file is a library: its catalogue variables are read by the scripts that source it.
# shellcheck disable=SC2034

[[ -n "${_SA_COMMON_LOADED:-}" ]] && return 0
_SA_COMMON_LOADED=1

# No audit sees a machine's data root (DESIGN.md D50, Section 7). A fresh render defaults to
# DATA_STORE external, so an inherited SYNTEK_DATA_ROOT would let a test file copies into a real
# root once its marker exists. Unset on first load: every script sources this file, and every
# process it starts inherits the unset environment. A case that needs a root makes a mktemp one
# holding its own marker and passes it per command, after this file is sourced.
unset SYNTEK_DATA_ROOT

SA_SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SA_ROOT="${SA_ROOT:-$(cd "$SA_SCRIPTS_DIR/../.." && pwd)}"
SA_ANSWERS_FILE=".copier-answers.syntek-author.yml"
: "${SCRIPT_NAME:=audit}"

# ── The one Python minimum (DESIGN.md D3, D49–D52; .claude/CLAUDE.md Section 9) ──
#
# The oldest Python the project's tools run on (the data-root resolver, the permissions script,
# the hooks, tooling/ and the Makefile), the update script (migrations/family-update.py, which
# runs on Copier's own Python) and the audits themselves; every shown Copier command asks uv
# for it. This is the audits' one copy of the number: each tool holds its own PYTHON_MIN, the
# Makefile PYTHON_MIN :=, CI's setup-python steps the same number, so moving to the next
# release is one change in each, found with grep -rn PYTHON_MIN and the number itself.
SA_PYTHON_MIN="3.14"
# The house form every shown copy or update command runs Copier in (D3): the minimum quoted,
# since unquoted the shell reads > as a redirection. docs-pairing.sh check 21 holds the shipped
# text and the repository's own to it; adopt-test.sh reads adopt.sh's printed plan with it.
SA_UVX_COPIER="uvx --python '>=$SA_PYTHON_MIN' copier"

# ── Logging and findings ─────────────────────────────────────────────────────

QUIET=${QUIET:-false}
log()  { $QUIET || printf '%s\n' "$*"; }
note() { printf '%s\n' "$*" >&2; }
die()  { printf '%s error: %s\n' "$SCRIPT_NAME" "$*" >&2; exit 2; }
bold() { $QUIET || printf '\033[1m%s\033[0m\n' "$*"; }

FINDINGS=()
finding() { FINDINGS+=("$1"); }

print_findings() {
  local f
  for f in "${FINDINGS[@]}"; do printf '  · %s\n' "$f"; done
}

# ── Self-test harness ────────────────────────────────────────────────────────
#
# SB rule 38: a guard nobody has seen fail is a guard nobody knows works. The baseline must be
# clean first ("a mutation proof on a broken baseline means nothing"), then each mutation must
# produce EXACTLY ONE finding carrying the expected text — a check that fires for the wrong
# reason fails the proof as loudly as one that never fires.

ST_FAILS=0
ST_PROBES=0

st_baseline() { # $1 = what the baseline is
  run_checks
  if [[ ${#FINDINGS[@]} -ne 0 ]]; then
    printf '\033[31m  ✗ %s already fails — a mutation proof on a broken baseline means nothing\033[0m\n' "$1" >&2
    printf '    %s\n' "${FINDINGS[@]}" >&2
    exit 2
  fi
  log "  ✓ $1 passes — the baseline is clean"
}

probe() { # $1 = label, $2 = a substring the single expected finding must contain
  ST_PROBES=$((ST_PROBES + 1))
  run_checks
  if [[ ${#FINDINGS[@]} -eq 1 ]] && [[ "${FINDINGS[0]}" == *"$2"* ]]; then
    log "  ✓ $1"
  else
    ST_FAILS=$((ST_FAILS + 1))
    printf '\033[31m  ✗ %s produced %d finding(s): %s\033[0m\n' \
      "$1" "${#FINDINGS[@]}" "$(printf '%s; ' "${FINDINGS[@]:-(none)}")"
  fi
}

probe_clean() { # $1 = label — a shape the checks must NOT flag
  ST_PROBES=$((ST_PROBES + 1))
  run_checks
  if [[ ${#FINDINGS[@]} -eq 0 ]]; then
    log "  ✓ $1"
  else
    ST_FAILS=$((ST_FAILS + 1))
    printf '\033[31m  ✗ %s produced %d finding(s): %s\033[0m\n' \
      "$1" "${#FINDINGS[@]}" "$(printf '%s; ' "${FINDINGS[@]}")"
  fi
}

st_finish() { # $1 = what the detector separates
  log ""
  if [[ "$ST_FAILS" -eq 0 ]]; then
    bold "✓ Self-test passed — $ST_PROBES probes: every check fires on its own mutation."
    return 0
  fi
  log "  the detector no longer separates $1 —"
  log "  fix the check, never the expectation."
  return 1
}

sa_mktemp() { mktemp -d "${TMPDIR:-/tmp}/syntek-author-audit.XXXXXX" || die "could not create a temporary directory"; }

# ── copier.yml readers ───────────────────────────────────────────────────────

# Every list item under a top-level key, unquoted, one per line. Comments and blank lines are
# skipped; the block ends at the next top-level key. Handles "double", 'single' (with '' as an
# escaped quote) and bare items, and strips a trailing comment from a bare item.
yaml_list() { # $1 = key, $2 = file
  [[ -f "$2" ]] || return 0
  awk -v key="$1" '
    function unq(s,   c, out, i, ch) {
      sub(/^[ \t]+/, "", s)
      c = substr(s, 1, 1)
      if (c == "\"") {
        out = ""; i = 2
        while (i <= length(s)) {
          ch = substr(s, i, 1)
          if (ch == "\\") { out = out substr(s, i + 1, 1); i += 2; continue }
          if (ch == "\"") break
          out = out ch; i++
        }
        return out
      }
      if (c == "\047") {
        out = ""; i = 2
        while (i <= length(s)) {
          ch = substr(s, i, 1)
          if (ch == "\047") { if (substr(s, i + 1, 1) == "\047") { out = out "\047"; i += 2; continue }; break }
          out = out ch; i++
        }
        return out
      }
      sub(/[ \t]+#.*$/, "", s); sub(/[ \t]+$/, "", s)
      return s
    }
    $0 ~ "^" key ":" { on = 1; next }
    on && /^[A-Za-z_][A-Za-z0-9_]*:/ { exit }
    on && /^[ \t]*#/ { next }
    on && /^[ \t]+- / { line = $0; sub(/^[ \t]+- /, "", line); print unq(line) }
  ' "$2"
}

registered_keys() { # $1 = copier.yml
  grep -oE '^[A-Z][A-Z0-9_]*:' "$1" 2>/dev/null | tr -d ':' | sort -u
}

norm_expr() { # collapse whitespace, prefer single quotes
  local e="$1"
  e="${e//\"/\'}"
  e="$(printf '%s' "$e" | tr -s '[:space:]' ' ')"
  e="${e#"${e%%[![:space:]]*}"}"; e="${e%"${e##*[![:space:]]}"}"
  printf '%s' "$e"
}

# Split a templated list item "<: if COND :>/path<: endif :>" into COND<TAB>path (path without
# its leading slash). Prints nothing for an untemplated item.
split_gated_item() {
  local re='^<:-?[[:space:]]*if[[:space:]]+(.+[^[:space:]-])[[:space:]]*-?:>(.*)<:-?[[:space:]]*endif[[:space:]]*-?:>$'
  if [[ "$1" =~ $re ]]; then
    printf '%s\t%s\n' "$(norm_expr "${BASH_REMATCH[1]}")" "${BASH_REMATCH[2]#/}"
  fi
}

# COND<TAB>path for every templated _exclude entry.
exclude_gates() { # $1 = copier.yml
  local item
  while IFS= read -r item; do
    split_gated_item "$item"
  done < <(yaml_list _exclude "$1")
}

# The SHIPPING gate of an exclusion condition: `not (G)` → G; `A == 'x' or not B` →
# `A != 'x' and B`. Returns 1 for a shape it cannot negate textually. G may hold balanced
# parentheses, as the .github gate's `(KEY | default('v'))` terms do (DESIGN.md Section 3.5,
# D53), but the parenthesis after `not` must close at the very end: `not (A) and not (B)` is
# not one negation. A parenthesis inside a quoted string is text.
negate_gate() {
  local c out="" atom rest inner ch i depth=1 quoted=false
  c="$(norm_expr "$1")"
  if [[ "$c" == 'not ('*')' ]]; then
    inner="${c:5:${#c}-6}"
    for (( i = 0; i < ${#inner}; i++ )); do
      ch="${inner:i:1}"
      if [[ "$ch" == "'" ]]; then
        if $quoted; then quoted=false; else quoted=true; fi
      elif ! $quoted && [[ "$ch" == '(' ]]; then
        depth=$((depth + 1))
      elif ! $quoted && [[ "$ch" == ')' ]]; then
        depth=$((depth - 1)); [[ $depth -eq 0 ]] && break
      fi
    done
    if [[ $depth -eq 1 ]] && ! $quoted; then norm_expr "$inner"; return 0; fi
  fi
  [[ "$c" == *'('* || "$c" == *' and '* ]] && return 1
  rest="$c"
  while :; do
    if [[ "$rest" == *' or '* ]]; then atom="${rest%% or *}"; rest="${rest#* or }"; else atom="$rest"; rest=""; fi
    if   [[ "$atom" =~ ^([A-Za-z_][A-Za-z0-9_]*)\ ==\ (.+)$ ]]; then atom="${BASH_REMATCH[1]} != ${BASH_REMATCH[2]}"
    elif [[ "$atom" =~ ^([A-Za-z_][A-Za-z0-9_]*)\ !=\ (.+)$ ]]; then atom="${BASH_REMATCH[1]} == ${BASH_REMATCH[2]}"
    elif [[ "$atom" =~ ^not\ ([A-Za-z_][A-Za-z0-9_]*)$ ]];     then atom="${BASH_REMATCH[1]}"
    elif [[ "$atom" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]];            then atom="not $atom"
    else return 1; fi
    out="${out:+$out and }$atom"
    [[ -z "$rest" ]] && break
  done
  printf '%s' "$out"
}

# ── The DESIGN.md catalogue ──────────────────────────────────────────────────
#
# Gates are written in a small vocabulary so a tree's answers can be tested against them:
#   always · optional · theology · fiction · business · books · wb · conlang · refs ·
#   proposal · sensitive · drive · ext · biz-ext · prop-ext · seed · fam-<family> — joined
#   with & for "and". Each carries its DOC_TYPE test (DESIGN.md Section 2), exactly as Section
#   3.5 writes it. A fam-<family> gate is one business document family chosen in
#   BUSINESS_FAMILIES (D39); the `business` family is always chosen, so its paths carry the plain
#   `business` gate. `drive` is the .github gate of D53, with the `| default()` terms Section 3.5
#   gives a path an earlier release shipped. ext, biz-ext and prop-ext are the three data-root
#   ignore files' gates (D50), each testing DATA_STORE by equality, so a later store value opens
#   nothing.

declare -A SA_GATE_EXPR=(
  [theology]="DOC_TYPE == 'theology'"
  [fiction]="DOC_TYPE == 'fiction'"
  [business]="DOC_TYPE == 'business'"
  [books]="DOC_TYPE != 'business'"
  [wb]="DOC_TYPE == 'fiction' and INCLUDE_WORLDBUILDING"
  [conlang]="DOC_TYPE == 'fiction' and INCLUDE_CONLANG"
  [refs]="INCLUDE_REFERENCES"
  [proposal]="DOC_TYPE != 'business' and INCLUDE_PROPOSAL"
  [sensitive]="DOC_TYPE != 'business' and INCLUDE_SENSITIVE_CONTENT"
  [drive]="DOC_TYPE == 'business' and (DATA_PROVIDER | default('google-drive')) == 'google-drive' and (DATA_STORE | default('repo')) == 'repo'"
  [ext]="DATA_STORE == 'external'"
  [biz-ext]="DOC_TYPE == 'business' and DATA_STORE == 'external'"
  [prop-ext]="DOC_TYPE != 'business' and INCLUDE_PROPOSAL and DATA_STORE == 'external'"
  [fam-legal]="DOC_TYPE == 'business' and 'legal' in BUSINESS_FAMILIES"
  [fam-email]="DOC_TYPE == 'business' and 'email' in BUSINESS_FAMILIES"
  [fam-accounting]="DOC_TYPE == 'business' and 'accounting' in BUSINESS_FAMILIES"
  [fam-social-media]="DOC_TYPE == 'business' and 'social-media' in BUSINESS_FAMILIES"
  [fam-msp-scp]="DOC_TYPE == 'business' and 'msp-scp' in BUSINESS_FAMILIES"
)

# The business document families (DESIGN.md D39), the default BUSINESS_FAMILIES answer, and
# v0.1.0's family folders, which v0.2.0 retired (D44): none may ship again.
SA_FAMILIES="business legal email accounting social-media msp-scp"
SA_FAMILIES_DEFAULT="business legal email accounting social-media"
SA_RETIRED_FAMILIES="proposals contracts policies correspondence finance marketing"

# Skills (DESIGN.md Section 5): name · gate · modes (TFB = THEOLOGY+FICTION+BUSINESS, TF, -).
SA_SKILLS=$(cat <<'EOF'
run-workflow        always    -
draft-section       always    TFB
adapt-section       always    TFB
improve-section     always    TFB
promote-section     always    TFB
learn-voice         always    TFB
fact-check          always    TFB
spelling            always    TFB
grammar             always    TFB
comprehension       always    TFB
flow                always    TFB
structure-review    always    TFB
build               always    TFB
grilling            always    TFB
grill-with-docs     always    TFB
handoff             always    TFB
prototype           always    TFB
teach               always    TFB
wayfinder           always    TFB
research            always    TFB
grill-me            always    -
wait-what           always    -
to-questionnaire    always    TFB
argument-audit      theology  -
category-check      theology  -
tradition-check     theology  -
steelman            theology  -
continuity          fiction   -
character-voice     fiction   -
causality           fiction   -
pacing              fiction   -
create-name         fiction   -
chart-character-arc fiction   -
create-creature     wb        -
design-quest        wb        -
build-language      conlang   -
add-word            conlang   -
design-script       conlang   -
pronounce           conlang   -
typeset             books     TF
clause-consistency  business  -
tone                business  -
obligation-check    business  -
business-documents     business          -
legal-documents        fam-legal         -
email-documents        fam-email         -
accounting-documents   fam-accounting    -
social-media-documents fam-social-media  -
msp-scp-documents      fam-msp-scp       -
add-reference       refs      -
approach-a-reader   proposal  TF
sensitivity-pass    sensitive TF
EOF
)

# Standards folders that carry a mode file (DESIGN.md Section 4.2).
SA_MODED_STANDARDS="method risk verification"
SA_MODE_FILES="THEOLOGY.md FICTION.md BUSINESS.md"
# A companion template's mode files beside a family-shared skill (D51): syntek-media ships
# MEDIA-<KIND>.md (MEDIA-BUSINESS.md, MEDIA-FICTION.md, MEDIA-NONFICTION.md) in the same seven
# folders. An audit accepts a name of this shape beside a shared SKILL.md in a project, and
# fails one anywhere under template/: this template's mode files never take the sibling's prefix.
SA_SIBLING_MODE_RE='^MEDIA-[A-Z0-9-]+\.md$'
is_sibling_mode() { [[ "${1##*/}" =~ $SA_SIBLING_MODE_RE ]]; } # a basename or a path
# Skill names reserved for the companion (DESIGN.md D58, Section 9 rule 4): syntek-media names
# its own skills media-<name> (media-research, media-teach, media-tone). Anchored at the start and
# read in lower case, so social-media-documents (D39) is untouched and Media-Teach is caught.
# No template skill takes the prefix, so no root Skill() deny line or Codex entry names one.
SA_SIBLING_SKILL_RE='^media-'
is_sibling_skill() { local n="${1##*/}"; [[ "${n,,}" =~ $SA_SIBLING_SKILL_RE ]]; } # a name or a path

mode_for_doc() { # theology → THEOLOGY.md
  case "$1" in theology) echo THEOLOGY.md ;; fiction) echo FICTION.md ;; business) echo BUSINESS.md ;; esac
}
doc_for_mode() { # THEOLOGY.md → theology
  case "$1" in THEOLOGY.md) echo theology ;; FICTION.md) echo fiction ;; BUSINESS.md) echo business ;; esac
}
modes_list() { # TFB → THEOLOGY.md FICTION.md BUSINESS.md
  local out=""
  [[ "$1" == *T* ]] && out+="THEOLOGY.md "
  [[ "$1" == *F* ]] && out+="FICTION.md "
  [[ "$1" == *B* ]] && out+="BUSINESS.md "
  printf '%s' "${out% }"
}

# Gated and required paths (DESIGN.md Sections 3.2, 3.5, 4). {L} is the content layer.
# Layer roots manuscript/ and library/ are checked on their own (content layer xor), so they are
# not rows here. kind: d = a real directory (never a link), f = file, l = a link whose target is
# exactly $SA_AGENTS_LINK_TARGET (the one link the template ships, D47: .agents/skills, never a
# copy of the skills and never a link at .agents itself, which breaks Codex's Linux sandbox).
# D50 adds the resolver and its map (always, template-owned), rules 09 (always), and the three
# data-root ignore files, which ship only under DATA_STORE external. D56 adds the guide guard
# and every how-to path (always), but the three variant chapters, each gated on its DOC_TYPE.
# D62 adds the project's own folders how-to/src/project, how-to/workflows/local and tooling/local
# (always, author-owned, pair-only) and their pairs.
SA_AGENTS_LINK_TARGET="../.claude/skills"
SA_PATHS=$(cat <<'EOF'
always             f  .copier-answers.syntek-author.yml
always             f  README.md
always             f  CONTEXT.md
always             f  Makefile
always             f  .gitignore
always             f  .mcp.json
always             f  .claude/CLAUDE.md
always             f  .claude/CONTEXT.md
always             f  .claude/MEMORY.md
always             f  .claude/settings.json
always             f  .claude/hooks/CONTEXT.md
always             f  .claude/hooks/CLAUDE.md
always             f  .claude/hooks/pre-compact-handoff.sh
always             f  .claude/hooks/context-threshold-handoff.sh
always             f  .claude/hooks/how-to-read-only.sh
always             d  how-to
always             d  how-to/docs
always             d  how-to/docs/syntek-author
always             d  how-to/src
always             d  how-to/src/TEMPLATE-GUIDE
always             d  how-to/src/TEMPLATE-GUIDE/syntek-author
always             d  how-to/workflows
always             d  how-to/workflows/syntek-author
always             d  how-to/workflows/syntek-author/01-update-the-template
always             d  how-to/workflows/syntek-author/02-recover-a-failed-update
always             d  how-to/workflows/syntek-author/03-enable-an-agent-client
always             d  how-to/workflows/syntek-author/04-set-up-the-data-root
always             d  how-to/src/project
always             d  how-to/workflows/local
always             f  how-to/CONTEXT.md
always             f  how-to/CLAUDE.md
always             f  how-to/docs/CONTEXT.md
always             f  how-to/docs/CLAUDE.md
always             f  how-to/src/CONTEXT.md
always             f  how-to/src/CLAUDE.md
always             f  how-to/src/TEMPLATE-GUIDE/CONTEXT.md
always             f  how-to/src/TEMPLATE-GUIDE/CLAUDE.md
always             f  how-to/src/TEMPLATE-GUIDE/agent-clients-and-mcp.md
always             f  how-to/src/TEMPLATE-GUIDE/the-data-root.md
always             f  how-to/src/TEMPLATE-GUIDE/updating-and-recovery.md
always             f  how-to/workflows/CONTEXT.md
always             f  how-to/workflows/CLAUDE.md
always             f  how-to/src/project/CONTEXT.md
always             f  how-to/src/project/CLAUDE.md
always             f  how-to/workflows/local/CONTEXT.md
always             f  how-to/workflows/local/CLAUDE.md
always             f  how-to/docs/syntek-author/CONTEXT.md
always             f  how-to/docs/syntek-author/CLAUDE.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/CONTEXT.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/CLAUDE.md
always             f  how-to/workflows/syntek-author/CONTEXT.md
always             f  how-to/workflows/syntek-author/CLAUDE.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/01-overview.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/02-prerequisites.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/03-quickstart.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/04-the-answers.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/05-what-gets-generated.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/06-a-tour-of-the-project.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/07-the-writing-loop.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/08-building-proofs.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/09-customising.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/10-a-second-template.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/11-adopting.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/12-troubleshooting.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/13-a-guide-to-skills.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/17-glossary.md
always             f  how-to/src/TEMPLATE-GUIDE/syntek-author/18-practising-and-feedback.md
always             f  how-to/docs/syntek-author/updating-the-template.md
always             f  how-to/docs/syntek-author/enabling-an-agent-client.md
always             f  how-to/docs/syntek-author/setting-up-the-data-root.md
always             f  how-to/workflows/syntek-author/01-update-the-template/CONTEXT.md
always             f  how-to/workflows/syntek-author/01-update-the-template/CLAUDE.md
always             f  how-to/workflows/syntek-author/01-update-the-template/STEPS.md
always             f  how-to/workflows/syntek-author/01-update-the-template/CHECKLIST.md
always             f  how-to/workflows/syntek-author/02-recover-a-failed-update/CONTEXT.md
always             f  how-to/workflows/syntek-author/02-recover-a-failed-update/CLAUDE.md
always             f  how-to/workflows/syntek-author/02-recover-a-failed-update/STEPS.md
always             f  how-to/workflows/syntek-author/02-recover-a-failed-update/CHECKLIST.md
always             f  how-to/workflows/syntek-author/03-enable-an-agent-client/CONTEXT.md
always             f  how-to/workflows/syntek-author/03-enable-an-agent-client/CLAUDE.md
always             f  how-to/workflows/syntek-author/03-enable-an-agent-client/STEPS.md
always             f  how-to/workflows/syntek-author/03-enable-an-agent-client/CHECKLIST.md
always             f  how-to/workflows/syntek-author/04-set-up-the-data-root/CONTEXT.md
always             f  how-to/workflows/syntek-author/04-set-up-the-data-root/CLAUDE.md
always             f  how-to/workflows/syntek-author/04-set-up-the-data-root/STEPS.md
always             f  how-to/workflows/syntek-author/04-set-up-the-data-root/CHECKLIST.md
theology           f  how-to/src/TEMPLATE-GUIDE/syntek-author/14-a-theology-book.md
fiction            f  how-to/src/TEMPLATE-GUIDE/syntek-author/15-a-novel.md
business           f  how-to/src/TEMPLATE-GUIDE/syntek-author/16-business-documents.md
always             f  .claude/skills/CONTEXT.md
always             f  .claude/skills/CLAUDE.md
always             f  .claude/rules/syntek-author/01-layout-and-routing.md
agents             d  .agents
agents             l  .agents/skills
always             f  .claude/syntek-author-agents.md
always             f  .claude/syntek-author-permissions.py
always             f  .claude/syntek-author-dataroot.py
always             f  .claude/syntek-author-dataroot.json
agents-md          f  AGENTS.md
gemini-md          f  GEMINI.md
cl-codex           f  .codex/config.toml
cl-codex           f  .codex/CONTEXT.md
cl-codex           f  .codex/CLAUDE.md
cl-gemini-cli      f  .gemini/settings.json
cl-gemini-cli      f  .gemini/CONTEXT.md
cl-gemini-cli      f  .gemini/CLAUDE.md
cl-antigravity     f  .agents/mcp_config.json
cl-opencode        f  opencode.json
always             f  .claude/rules/syntek-author/02-skills.md
always             f  .claude/rules/syntek-author/03-authorship.md
always             f  .claude/rules/syntek-author/04-build-pipeline.md
always             f  .claude/rules/syntek-author/05-model-allocation.md
always             f  .claude/rules/syntek-author/06-global-rules.md
always             f  .claude/rules/syntek-author/07-session-boundaries.md
always             f  .claude/rules/syntek-author/08-naming-and-memory.md
always             f  .claude/rules/syntek-author/09-data-root.md
always             f  .claude/rules/syntek-author/00-project.md
always             d  handoffs
always             d  learning
always             d  assets
always             d  {L}/docs/reference
always             d  {L}/docs/project
always             d  {L}/src
always             d  {L}/workflows/local
always             d  {L}/workflows/01-draft-a-section
always             d  {L}/workflows/02-adapt-a-draft
always             d  {L}/workflows/03-improve-your-draft
always             d  {L}/workflows/04-promote-a-section
always             d  {L}/workflows/06-build-a-proof
always             d  {L}/workflows/07-learn-from-your-edits
always             f  {L}/docs/reference/section-anatomy.md
always             f  {L}/docs/reference/drafting-with-ai.md
always             f  {L}/docs/reference/the-status-ladders.md
books              d  manuscript/workflows/05-review-a-chapter
business           d  library/workflows/05-review-a-document
business           d  library/workflows/08-ingest-an-existing-document
theology           d  manuscript/workflows/10-steelman-the-objections
theology           f  manuscript/docs/reference/main-text-and-footnotes.md
fiction            f  manuscript/docs/reference/scene-craft.md
business           f  library/docs/reference/document-anatomy.md
business           f  library/docs/reference/latex-deliverables.md
business           f  library/docs/reference/versioning-and-the-register.md
business           f  library/docs/reference/simplified-technical-english.md
business           d  library/src/business
business           d  library/src/business/templates
business           d  library/src/business/client-docs
business           f  library/src/business/drafts/README.md
business           f  library/docs/reference/business-standards.md
business           d  library/workflows/10-create-a-business-document
fam-legal          d  library/src/legal
fam-legal          d  library/src/legal/templates
fam-legal          d  library/src/legal/client-docs
fam-legal          f  library/src/legal/drafts/README.md
fam-legal          f  library/docs/reference/legal-standards.md
fam-legal          d  library/workflows/11-create-a-legal-document
fam-email          d  library/src/email
fam-email          d  library/src/email/templates
fam-email          d  library/src/email/client-emails
fam-email          d  library/src/email/supplier-emails
fam-email          f  library/src/email/drafts/README.md
fam-email          f  library/docs/reference/email-standards.md
fam-email          f  library/docs/reference/EMAIL-ANATOMY-AND-NAMING.md
fam-email          d  library/workflows/12-write-an-email
fam-accounting     d  library/src/accounting
fam-accounting     d  library/src/accounting/templates
fam-accounting     d  library/src/accounting/client-docs
fam-accounting     f  library/src/accounting/drafts/README.md
fam-accounting     f  library/docs/reference/accounting-standards.md
fam-accounting     d  library/workflows/13-create-an-accounting-document
fam-social-media   d  library/src/social-media
fam-social-media   d  library/src/social-media/templates
fam-social-media   d  library/src/social-media/client-docs
fam-social-media   f  library/src/social-media/drafts/README.md
fam-social-media   f  library/docs/reference/social-media-standards.md
fam-social-media   d  library/workflows/14-create-a-social-media-document
fam-msp-scp        d  library/src/msp-scp
fam-msp-scp        d  library/src/msp-scp/templates
fam-msp-scp        d  library/src/msp-scp/client-docs
fam-msp-scp        f  library/src/msp-scp/drafts/README.md
fam-msp-scp        f  library/docs/reference/msp-scp-standards.md
fam-msp-scp        f  library/docs/reference/MSP-SCP-POLICY-SUITE.md
fam-msp-scp        d  library/workflows/15-create-an-msp-scp-document
always             d  planning/docs/reference
always             d  planning/docs/project
always             d  planning/workflows/local
always             f  planning/src/outline.md
always             d  planning/src/units
always             d  planning/src/maps
always             d  planning/src/reviews
always             d  planning/src/questionnaires
always             d  planning/workflows/01-plan-a-unit
always             d  planning/workflows/09-review-the-whole-work
always             f  planning/docs/reference/unit-briefs.md
always             f  planning/docs/reference/reviews-are-advice.md
always             f  planning/docs/reference/decision-maps.md
theology           d  planning/src/arguments
theology           d  planning/workflows/02-map-the-argument
theology           f  planning/docs/reference/argument-maps.md
fiction            f  planning/src/causality.md
fiction            f  planning/src/timeline.md
fiction            f  planning/src/continuity.md
fiction            d  planning/src/arcs
fiction            d  planning/workflows/03-chart-the-causality
fiction            d  planning/workflows/04-chart-a-character-arc
fiction            f  planning/docs/reference/causality-chains.md
fiction            f  planning/docs/reference/character-arcs.md
wb                 d  planning/src/quests
wb                 d  planning/workflows/05-design-a-quest
wb                 f  planning/docs/reference/quest-design.md
business           f  planning/src/document-register.md
business           f  planning/src/review-schedule.md
business           f  planning/src/precedence.md
business           d  planning/src/approvals
business           d  planning/workflows/06-run-a-review-cycle
business           d  planning/workflows/07-record-an-approval
business           d  planning/workflows/08-update-the-register
business           f  planning/docs/reference/the-document-register.md
always             d  research/docs/reference
always             d  research/docs/project
always             d  research/workflows/local
always             d  research/src/sources
always             d  research/src/evidence
always             d  research/src/notes
always             d  research/workflows/01-ingest-a-source
always             d  research/workflows/02-verify-a-claim
always             f  research/docs/reference/ingesting-sources.md
always             f  research/docs/reference/vetting-evidence.md
theology           d  research/src/contested-readings
theology           d  research/workflows/03-map-a-contested-reading
theology           f  research/docs/reference/contested-readings.md
fiction            d  research/src/setting
fiction            f  research/src/permissions.md
fiction            f  research/docs/reference/real-world-detail.md
sensitive          d  research/src/testimony
sensitive          d  research/workflows/05-handle-testimony-safely
sensitive          f  research/docs/reference/handling-testimony.md
proposal           d  proposal
proposal           d  proposal/docs/reference
proposal           d  proposal/docs/project
proposal           d  proposal/workflows/local
proposal           d  proposal/workflows/01-assemble-the-proposal
proposal           d  proposal/workflows/02-approach-a-reader
proposal           d  proposal/workflows/03-update-the-tracker
proposal           f  proposal/docs/reference/comp-titles.md
proposal           f  proposal/docs/reference/approaching-readers.md
proposal           f  proposal/src/sample/sample-index.md
theology&proposal  d  proposal/src/book-proposal
theology&proposal  f  proposal/src/endorsements/tracker.md
theology&proposal  f  proposal/docs/reference/book-proposal-anatomy.md
fiction&proposal   f  proposal/src/query-letter.md
fiction&proposal   f  proposal/src/synopsis-short.md
fiction&proposal   f  proposal/src/synopsis-long.md
fiction&proposal   f  proposal/src/comp-titles.md
fiction&proposal   f  proposal/src/submissions/tracker.md
fiction&proposal   f  proposal/docs/reference/query-package-anatomy.md
fiction            d  world
fiction            d  world/docs/reference
fiction            d  world/docs/project
fiction            d  world/workflows/local
fiction            f  world/src/names-register.md
fiction            d  world/src/characters
fiction            d  world/src/places
fiction            f  world/src/.gitignore
fiction            d  world/workflows/01-create-a-character
fiction            d  world/workflows/02-create-a-place
fiction            d  world/workflows/03-name-something
fiction            f  world/docs/reference/story-bible.md
fiction            f  world/docs/reference/naming.md
wb                 d  world/src/creatures
wb                 d  world/src/cultures
wb                 d  world/workflows/04-create-a-creature
wb                 d  world/workflows/05-create-a-culture
wb                 f  world/docs/reference/creatures.md
wb                 f  world/docs/reference/cultures.md
wb                 d  world/src/peoples
wb                 d  world/src/history
wb                 f  world/src/history/eras.md
wb                 d  world/workflows/10-create-a-people
wb                 d  world/workflows/11-chart-the-world-history
wb                 f  world/docs/reference/peoples.md
wb                 f  world/docs/reference/world-history.md
conlang            d  world/src/languages
conlang            d  world/workflows/06-build-a-language
conlang            d  world/workflows/07-add-a-word
conlang            d  world/workflows/08-design-a-script
conlang            d  world/workflows/09-record-a-pronunciation
conlang            f  world/docs/reference/building-a-language.md
conlang            f  world/docs/reference/lexicon-format.md
conlang            f  world/docs/reference/writing-systems.md
conlang            f  world/docs/reference/pronunciation.md
conlang            f  tooling/lexicon.py
conlang            f  tooling/script.py
conlang            f  tooling/font.py
conlang            f  tooling/conlang_common.py
conlang            d  tooling/data
conlang            f  tooling/data/core-concepts.toml
always             f  standards/style/style-sheet.md
always             f  standards/style/voice-notes.md
always             f  standards/style/terminology.md
always             d  standards/style/samples
always             d  standards/style/ledger
always             f  standards/style/ledger/provenance.md
always             f  standards/method/method.md
always             f  standards/risk/risk.md
always             f  standards/verification/verification.md
sensitive          f  standards/risk/sensitive-content.md
refs               d  standards/referencing
refs               f  tooling/schema.sql
refs               f  tooling/seed-refs.sql
refs               f  tooling/export_refs.py
refs               f  tooling/harvard.csl
business           d  standards/brand
business           f  standards/brand/brand-voice.md
business           f  standards/brand/brand-guide.md
business           f  standards/brand/disclaimers.md
always             d  tooling/latex
always             f  tooling/latex/symbol-fallback.tex
always             f  tooling/latex/compare.tex
always             f  tooling/project.mk
always             d  tooling/local
always             f  tooling/local/CONTEXT.md
always             f  tooling/local/CLAUDE.md
business           f  tooling/latex/house-preamble.tex
business           f  tooling/latex/skeleton.tex
books              f  tooling/latex/housebook.cls
books              f  tooling/book.latex
always             f  tooling/texcheck.py
always             d  tooling/pandoc
always             f  tooling/pandoc/house.lua
always             f  tooling/defaults.yaml
always             f  tooling/provenance.py
always             f  tooling/compare.py
always             f  tooling/compare.yaml
books              d  typeset
books              d  typeset/docs/reference
books              d  typeset/docs/project
books              d  typeset/src
books              d  typeset/src/frontmatter
books              d  typeset/src/backmatter
books              d  typeset/src/units
books              f  typeset/src/units/.base/README.md
books              f  typeset/src/page-design.md
books              f  typeset/src/book.tex
books              d  typeset/workflows/local
books              d  typeset/workflows/01-design-the-page
books              d  typeset/workflows/02-typeset-a-chapter
books              d  typeset/workflows/03-retypeset-after-edits
books              d  typeset/workflows/04-typeset-the-book
books              f  typeset/docs/reference/the-typesetting-pipeline.md
books              f  typeset/docs/reference/the-house-class.md
books              f  typeset/docs/reference/the-fidelity-check.md
books              f  typeset/docs/reference/semantic-markdown.md
conlang            f  typeset/docs/reference/conlang-in-print.md
drive              d  .github
biz-ext            f  library/src/.gitignore
ext                f  research/src/.gitignore
prop-ext           f  proposal/src/.gitignore
books&seed         d  manuscript/src/01-example-chapter
books&seed         f  planning/src/units/01-example-chapter.md
theology&seed      f  planning/src/arguments/01-example-chapter.md
business&seed      d  library/src/business/drafts/example-proposal
business&seed      f  planning/src/units/example-proposal.md
books&seed         f  standards/style/ledger/01-example-chapter--the-turn.md
books&seed         f  standards/style/ledger/01-example-chapter--opening.md
business&seed      f  standards/style/ledger/example-proposal--scope.md
conlang&seed       d  world/src/languages/example-proto
conlang&seed       d  world/src/languages/example-tongue
conlang&seed       f  research/src/setting/example-model-classical-latin.md
conlang&seed       f  research/src/setting/example-model-old-spanish.md
conlang&seed       f  research/src/setting/example-model-ogham.md
wb&seed            f  world/src/peoples/example-people.md
wb&seed            f  world/src/cultures/example-culture.md
EOF
)

# Paths that must never reach a generated project: the template's own state (the family-shared
# manifest of D48 and the migrations, its outside-link script included), the retired agent and
# command tiers (DESIGN.md D5), and .claude/mcp_config.json, retired before release for
# .agents/mcp_config.json (D47).
SA_NEVER="copier.yml DESIGN.md adopt template migrations .copier-answers.yml family-shared.json .github/scripts .github/workflows/audit-template.yml .claude/agents .claude/commands .claude/mcp_config.json"

# Seeds (DESIGN.md Section 3.1): the registers and style trio, the proposal package stubs, the
# business brand files, and the author-filled index pairs (the map index, and the pair of every
# layer's docs/project/ and workflows/local/).
SA_INDEX_SEED_LAYERS="manuscript library planning research proposal world typeset"
SA_INDEX_SEEDS="planning/src/maps/CONTEXT.md$(for l in $SA_INDEX_SEED_LAYERS; do for d in docs/project workflows/local; do printf ' %s/%s/CONTEXT.md %s/%s/CLAUDE.md' "$l" "$d" "$l" "$d"; done; done)"
SA_BRAND_SEEDS="standards/brand/brand-voice.md standards/brand/brand-guide.md"
SA_PROPOSAL_STUBS="proposal/src/book-proposal/01-overview-and-hook.md proposal/src/book-proposal/02-why-now.md proposal/src/book-proposal/03-audience.md proposal/src/book-proposal/04-comparable-titles.md proposal/src/book-proposal/05-chapter-outline.md proposal/src/book-proposal/06-about-the-author.md proposal/src/book-proposal/07-endorsements-and-reach.md proposal/src/book-proposal/08-sample-chapters.md proposal/src/query-letter.md proposal/src/synopsis-short.md proposal/src/synopsis-long.md proposal/src/comp-titles.md"
SA_SEEDS=".claude/rules/syntek-author/00-project.md tooling/project.mk README.md CONTEXT.md .gitignore .mcp.json .claude/CLAUDE.md .claude/CONTEXT.md .claude/MEMORY.md .claude/settings.json .claude/skills/CONTEXT.md .claude/skills/CLAUDE.md standards/style/style-sheet.md standards/style/voice-notes.md standards/style/terminology.md standards/style/ledger/provenance.md planning/src/outline.md planning/src/causality.md planning/src/timeline.md planning/src/continuity.md world/src/names-register.md planning/src/document-register.md planning/src/review-schedule.md planning/src/precedence.md standards/brand/disclaimers.md tooling/seed-refs.sql research/src/permissions.md proposal/src/endorsements/tracker.md proposal/src/submissions/tracker.md proposal/src/sample/sample-index.md world/src/history/eras.md typeset/src/page-design.md typeset/src/book.tex $SA_PROPOSAL_STUBS $SA_BRAND_SEEDS $SA_INDEX_SEEDS"

# Seed-once examples (DESIGN.md Section 3.2).
SA_EXAMPLES="manuscript/src/01-example-chapter planning/src/units/01-example-chapter.md planning/src/arguments/01-example-chapter.md library/src/business/drafts/example-proposal planning/src/units/example-proposal.md standards/style/ledger/01-example-chapter--the-turn.md standards/style/ledger/01-example-chapter--opening.md standards/style/ledger/example-proposal--scope.md world/src/languages/example-proto world/src/languages/example-tongue research/src/setting/example-model-classical-latin.md research/src/setting/example-model-old-spanish.md research/src/setting/example-model-ogham.md world/src/peoples/example-people.md world/src/cultures/example-culture.md"
SA_EXAMPLE_GATE="_copier_operation == 'update' or not SEED_EXAMPLES"

# Copy-only shared paths (DESIGN.md Section 3.6, D47): the other coding agents' entrypoints, the
# .agents/skills link, Antigravity's .agents/mcp_config.json and the client settings. Written by
# a copy, never by an update: each needs an anchored _skip_if_exists line AND an _exclude line
# gated on the update. .agents itself is a real folder, never a link and never copy-only.
SA_COPY_ONLY="AGENTS.md GEMINI.md .agents/skills .agents/mcp_config.json .codex/config.toml .codex/CONTEXT.md .codex/CLAUDE.md .gemini/settings.json .gemini/CONTEXT.md .gemini/CLAUDE.md opencode.json"
# The shared working practice (DESIGN.md D51, Section 3.6): the seven working-practice SKILL.md
# files, the two session hooks and the guide guard (D56), all mode 755, with the .claude/hooks/
# pair, and the handoffs/ pair (both pairs neutral and token-free, so neither copy order
# collides), copy-only in every family template and kept current by migrations/family-update.py
# (D52), which refreshes only what migrations/family-refresh.json lists. Each needs an anchored
# _skip_if_exists line and an _exclude line gated on the update, file by file (never the folder:
# the skill folders also hold this template's own mode files). Kept apart from SA_COPY_ONLY, which
# update-test.sh reads as "a client's files": these ship to every project, whatever AGENT_CLIENTS
# says.
SA_SHARED_PRACTICE=".claude/skills/grill-me/SKILL.md .claude/skills/grill-with-docs/SKILL.md .claude/skills/grilling/SKILL.md .claude/skills/handoff/SKILL.md .claude/skills/to-questionnaire/SKILL.md .claude/skills/wait-what/SKILL.md .claude/skills/wayfinder/SKILL.md .claude/hooks/pre-compact-handoff.sh .claude/hooks/context-threshold-handoff.sh .claude/hooks/CONTEXT.md .claude/hooks/CLAUDE.md handoffs/CONTEXT.md handoffs/CLAUDE.md .claude/hooks/how-to-read-only.sh"
SA_SHARED_HOOKS=".claude/hooks/pre-compact-handoff.sh .claude/hooks/context-threshold-handoff.sh .claude/hooks/how-to-read-only.sh"
# The shared how-to files (DESIGN.md D56, Section 3.6): the five container pairs of the user
# guide and its three shared chapters, copy-only, family-shared, refreshed by D52's script
# exactly as the working practice above, and restored by it on every update with the rest of
# how-to/ (migrations/family-refresh.json "restore"). D62 appends the pairs of the project's own
# how-to folders (SA_HOWTO_LOCAL below): copy-only, family-shared and refreshed like the rest,
# but never restored, since everything under those two folders is the owner's.
SA_SHARED_HOWTO="how-to/CONTEXT.md how-to/CLAUDE.md how-to/docs/CONTEXT.md how-to/docs/CLAUDE.md how-to/src/CONTEXT.md how-to/src/CLAUDE.md how-to/src/TEMPLATE-GUIDE/CONTEXT.md how-to/src/TEMPLATE-GUIDE/CLAUDE.md how-to/src/TEMPLATE-GUIDE/agent-clients-and-mcp.md how-to/src/TEMPLATE-GUIDE/the-data-root.md how-to/src/TEMPLATE-GUIDE/updating-and-recovery.md how-to/workflows/CONTEXT.md how-to/workflows/CLAUDE.md how-to/src/project/CONTEXT.md how-to/src/project/CLAUDE.md how-to/workflows/local/CONTEXT.md how-to/workflows/local/CLAUDE.md"
# Every file D52's script refreshes: D51's working practice (the guide guard among it) and
# D56's shared how-to files.
SA_SHARED_REFRESH="$SA_SHARED_PRACTICE $SA_SHARED_HOWTO"
# This template's own refreshed files (DESIGN.md D62): the tooling/local/ pair, copy-only (an
# anchored _skip_if_exists line and an update-gated _exclude line, file by file) and listed in
# this template's migrations/family-refresh.json "refresh", so an existing project receives it,
# but NOT family-shared: it is never in family-shared.json, never in SA_COPY_ONLY (a client's
# files) and never restored. family-refresh.json "refresh" is SA_SHARED_REFRESH plus this list.
SA_OWN_REFRESH="tooling/local/CONTEXT.md tooling/local/CLAUDE.md"
# The project's own how-to folders (DESIGN.md D62): author-owned and pair-only. The guide guard
# lets a file tool through to them and D52's restore never reads, writes or lists a path under
# them, their shipped pairs included (both hard-code the same two paths).
SA_HOWTO_LOCAL="how-to/src/project how-to/workflows/local"
# This template's own how-to folders (D56): template-owned, the only other how-to paths it ships.
SA_HOWTO_OWN="how-to/docs/syntek-author how-to/src/TEMPLATE-GUIDE/syntek-author how-to/workflows/syntek-author"
# The folders family-refresh.json lists under "restore" (D56).
SA_RESTORE_DIRS="how-to"
# The guide guard (D56): its script, matcher and command, and the denies the seed and
# family-refresh.json hold (Claude Code checks every file-writing tool against Edit rules).
SA_HOWTO_GUARD=".claude/hooks/how-to-read-only.sh"
SA_HOWTO_GUARD_MATCHER="Edit|Write|MultiEdit|NotebookEdit"
SA_HOWTO_GUARD_CMD="$(cat <<'EOF'
bash -c 'ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0; [ -f "$ROOT/.claude/hooks/how-to-read-only.sh" ] || exit 0; exec bash "$ROOT/.claude/hooks/how-to-read-only.sh"'
EOF
)"
# D62: the six guide denies, space-separated and in this order, which stand straight after
# Edit(build/**) in the seed and in family-refresh.json. A rule matching a folder denies
# everything beneath it, so the container levels name their .md files, never *, and the
# project's own folders (SA_HOWTO_LOCAL) stay writable. No rule holds a space.
SA_HOWTO_DENY="Edit(/how-to/*.md) Edit(/how-to/docs/**) Edit(/how-to/src/*.md) Edit(/how-to/src/TEMPLATE-GUIDE/**) Edit(/how-to/workflows/*.md) Edit(/how-to/workflows/syntek-*/**)"
# The rule the six replace (D56's): never in the seed, a render or the refresh deny list; the one
# "old" of family-refresh.json's settings.supersedes entry, whose "new" is SA_HOWTO_DENY.
SA_HOWTO_DENY_OLD="Edit(/how-to/**)"
# The folders that hold copy-only paths. Each needs an _exclude line of its own gated on the
# update: Copier 9.17.1 creates an EMPTY folder on an update that crosses the release which
# introduced it, even when every path inside it is excluded.
SA_COPY_ONLY_DIRS=".agents .codex .gemini"
SA_COPY_ONLY_GATE="_copier_operation == 'update'"

# ── The MCP servers (DESIGN.md D54) ──────────────────────────────────────────
#
# Every family template declares the same two servers, pinned, in .mcp.json and in each client
# file it ships. The audits and the integration tests compare against these, never against a
# copy of their own. The servers in the order every file declares them, and the five files that
# declare them (the paths migrations/family-refresh.json lists under its "mcp" key).
SA_MCP_SERVERS="code-review-graph scrapling"
SA_MCP_FILES=".mcp.json .agents/mcp_config.json .codex/config.toml .gemini/settings.json opencode.json"
# The pins, one word each. One word holds [ai], a glob: split it with read -ra, or under set -f.
SA_MCP_PINS="code-review-graph==2.3.9 scrapling[ai]==0.4.15 playwright==1.64.0 patchright==1.64.3"
# code-review-graph's --tools value: 29 names, comma-joined, 636 characters, and never
# embed_graph_tool. The tool validates none of it: an unknown name is ignored, a misspelt one
# silently drops that tool, and an empty value exposes all 30.
_sa_crg_tools=(
  build_or_update_graph_tool run_postprocess_tool get_minimal_context_tool get_impact_radius_tool
  query_graph_tool get_review_context_tool semantic_search_nodes_tool list_graph_stats_tool
  get_docs_section_tool find_large_functions_tool list_flows_tool get_flow_tool
  get_affected_flows_tool list_communities_tool get_community_tool get_architecture_overview_tool
  detect_changes_tool refactor_tool apply_refactor_tool generate_wiki_tool get_wiki_page_tool
  get_hub_nodes_tool get_bridge_nodes_tool get_knowledge_gaps_tool get_surprising_connections_tool
  get_suggested_questions_tool traverse_graph_tool list_repos_tool cross_repo_search_tool
)
SA_CRG_TOOLS="$(IFS=,; printf '%s' "${_sa_crg_tools[*]}")"
unset _sa_crg_tools
# The keys of code-review-graph's env (OpenCode: environment), in order, each "": no key is
# shipped and no cloud embedding is accepted. Scrapling has no env.
SA_CRG_BLANK_KEYS="GOOGLE_API_KEY VOYAGE_API_KEY MINIMAX_API_KEY CRG_OPENAI_API_KEY CRG_OPENAI_BASE_URL CRG_ACCEPT_CLOUD_EMBEDDINGS"
# Their permission rules, as the seed settings.json and family-refresh.json hold them: the eight
# asks in this order, and the one deny (the seed's last deny).
SA_MCP_ASKS="mcp__scrapling__stealthy_fetch mcp__scrapling__bulk_stealthy_fetch mcp__scrapling__open_session mcp__scrapling__session_fetch mcp__scrapling__fetch mcp__scrapling__bulk_fetch mcp__code-review-graph__apply_refactor_tool mcp__code-review-graph__generate_wiki_tool"
SA_MCP_DENY="mcp__code-review-graph__embed_graph_tool"
# template/.mcp.json and template/.agents/mcp_config.json, byte for byte (one set of bytes, D48):
# 1308 bytes, its trailing newline included.
SA_MCP_SHARED="$(cat <<EOF
{
  "mcpServers": {
    "code-review-graph": {
      "command": "uvx",
      "args": [
        "code-review-graph==2.3.9",
        "serve",
        "--tools",
        "$SA_CRG_TOOLS"
      ],
      "env": {
        "GOOGLE_API_KEY": "",
        "VOYAGE_API_KEY": "",
        "MINIMAX_API_KEY": "",
        "CRG_OPENAI_API_KEY": "",
        "CRG_OPENAI_BASE_URL": "",
        "CRG_ACCEPT_CLOUD_EMBEDDINGS": ""
      }
    },
    "scrapling": {
      "command": "uvx",
      "args": [
        "--from",
        "scrapling[ai]==0.4.15",
        "--with",
        "playwright==1.64.0",
        "--with",
        "patchright==1.64.3",
        "scrapling",
        "mcp"
      ]
    }
  }
}
EOF
)"$'\n'
# What a project that took syntek-media 0.4.x first still holds at .agents/mcp_config.json: 23
# bytes and no server. coexist-test.sh's dummy sibling and the media-first scenario write it.
SA_MEDIA04_AGENTS_MCP=$'{\n  "mcpServers": {}\n}\n'
# What code-review-graph's install writes (its CLAUDE.md section, its Git pre-commit hook), one
# marker per line. Each is built from two halves, so this file never holds a marker whole and a
# scan of every tracked file never matches its own constant.
SA_CRG_INSTALL_MARKERS="$(printf '%s\n' \
  '<!-- code-review-graph'" MCP tools -->" \
  '# >>> code-review-graph'" pre-commit hook >>>")"

# ── The data root (DESIGN.md D50, D53) ───────────────────────────────────────
#
# The resolver and its map (template-owned, in every project), the marker an owner creates at a
# root, the three ignore files (under DATA_STORE external only) and the sibling's answers file,
# which copier.yml reads as _external_data.peer.
SA_DATAROOT_PY=".claude/syntek-author-dataroot.py"
SA_DATAROOT_MAP=".claude/syntek-author-dataroot.json"
SA_DATAROOT_MARKER=".syntek-data-root"
SA_DATAROOT_IGNORES="library/src/.gitignore research/src/.gitignore proposal/src/.gitignore"
SA_PEER_ANSWERS_FILE=".copier-answers.syntek-media.yml"
# The guard (D50 Section 6): the seed settings.json's one PreToolUse entry, its command exactly
# as Claude Code receives it (JSON-decoded), its matcher and timeout, and the line the resolver's
# guard prints when it blocks. Seed-only: family-refresh.json never lists it.
SA_GUARD_MATCHER="Edit|Write|MultiEdit|NotebookEdit|Grep|Glob"
SA_GUARD_TIMEOUT=10
SA_GUARD_CMD="$(cat <<'EOF'
bash -c 'ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0; for f in "$ROOT"/.claude/syntek-*-dataroot.py; do [ -f "$f" ] && exec python3 "$f" guard; done; exit 0'
EOF
)"
SA_GUARD_LINE="This path is under the data root; records there are filed with the project's data-root commands (see the bridge, .claude/syntek-*-agents.md), never edited in place."
# The seed .gitignore: the code-review-graph line (D54, every project), and the heading line of
# the data-root pointer, present once under external and absent under repo.
SA_CRG_IGNORE_LINE="/.code-review-graph/"
SA_GITIGNORE_DATAROOT_LINE="# Binary records — filed under the data root (DATA_STORE external); none ignored here"
# The store guard step both Drive workflows hold (D53), after 'Checkout repository' and before
# 'Authenticate to Google Cloud'.
SA_DRIVE_GUARD_STEP="Stop unless the documents are kept in the repository"

# The path-scoped rules and the start-up budget (DESIGN.md D59, Section 4.1). The budget holds a
# render's always-loaded instruction files (the seed .claude/CLAUDE.md, its imports and every
# rules file under .claude/rules/syntek-author/ without paths frontmatter); the limit is Claude Code's on-demand per-file limit on
# a 200K window. The globs are Section 4.1's two frontmatter blocks, one a line, in order.
SA_STARTUP_BUDGET=105000
SA_SCOPED_LIMIT=40000
SA_RULE_PATHS_04='Makefile
tooling/**
build/**
typeset/**
**/*.{cls,sty,bib,csl,latex,lua}
{manuscript,library}/workflows/*-build-a-proof/**
{manuscript,library}/workflows/local/*-build-a-proof/**
.claude/skills/{build,typeset}/**
how-to/src/TEMPLATE-GUIDE/syntek-author/08-building-proofs.md'
SA_RULE_PATHS_09='**/external.toml
.claude/syntek-*-dataroot.*
{library,research,proposal,world}/src/.gitignore
{library,research,proposal,world}/src/**/*.{pdf,doc,docx,xls,xlsx,ppt,pptx,odt,ods,odp,zip,7z,tar,gz,eml,msg,PDF,DOC,DOCX,XLS,XLSX,PPT,PPTX,ODT,ODS,ODP,ZIP,7Z,TAR,GZ,EML,MSG}
{library,research,proposal,world}/src/**/*.{png,jpg,jpeg,tif,tiff,heic,webp,gif,psd,bmp,dng,exr,PNG,JPG,JPEG,TIF,TIFF,HEIC,WEBP,GIF,PSD,BMP,DNG,EXR}
{library,research,proposal,world}/src/**/*.{mp3,wav,flac,m4a,ogg,aac,aif,aiff,opus,pcm,MP3,WAV,FLAC,M4A,OGG,AAC,AIF,AIFF,OPUS,PCM}
{library,research,proposal,world}/src/**/*.{mp4,mov,mkv,webm,mxf,m4v,mts,m2ts,avi,braw,r3d,MP4,MOV,MKV,WEBM,MXF,M4V,MTS,M2TS,AVI,BRAW,R3D}
assets/**
how-to/src/TEMPLATE-GUIDE/the-data-root.md
how-to/docs/syntek-author/setting-up-the-data-root.md
how-to/workflows/syntek-author/04-set-up-the-data-root/**'

# The root spine (DESIGN.md Section 2, Token discipline), plus the answers file, which differs
# between every pair of renders by construction.
SA_ROOT_SPINE=".claude/CLAUDE.md CONTEXT.md README.md Makefile tooling/defaults.yaml .claude/settings.json .copier-answers.syntek-author.yml"
SA_ROOT_SPINE_GLOBS=".claude/rules/syntek-author/*.md"

# Tokens that may appear anywhere (DESIGN.md Section 2): identity and locale.
SA_IDENTITY_TOKENS="PROJECT_NAME PROJECT_SLUG AUTHOR_NAME AUTHOR_FIRST_NAME DATE TIMEZONE"
SA_COPIER_VARS="_copier_operation _copier_answers _copier_conf"

# Author-owned, pair-only folders (DESIGN.md Section 3.3). Globs are bash patterns on
# tree-relative directory paths. D62 adds the project's own how-to folders and tooling/local
# (how-to/workflows/local is also matched by */workflows/local; it is named for clarity).
SA_PAIR_ONLY_GLOBS="*/docs/project */workflows/local docs/project workflows/local standards/style/samples standards/style/ledger planning/src/units planning/src/maps planning/src/reviews planning/src/questionnaires planning/src/arguments planning/src/arcs planning/src/quests planning/src/approvals world/src/* research/src/* handoffs learning assets how-to/src/project how-to/workflows/local tooling/local"

# ── Spine and gate sets, built from the catalogue and copier.yml together ────

declare -A SA_SPINE_EXACT=()
declare -A SA_SEED_SET=()
SA_EXAMPLE_LIST=()
SA_GATED_LIST=()
SA_ALLOWED_GATES=()
SA_SETS_FOR=""

# Build once per copier.yml. A missing copier.yml leaves the catalogue alone in charge, which is
# what a partial tree needs: the audits still know DESIGN.md's answer.
build_sets() { # $1 = copier.yml (may be absent)
  local copier="${1:-}" p cond path gate g s m expr
  [[ "$SA_SETS_FOR" == "x$copier" ]] && return 0
  SA_SETS_FOR="x$copier"
  SA_SPINE_EXACT=(); SA_SEED_SET=(); SA_EXAMPLE_LIST=(); SA_GATED_LIST=(); SA_ALLOWED_GATES=()

  for p in $SA_ROOT_SPINE; do SA_SPINE_EXACT["$p"]=1; done
  for p in $SA_SEEDS; do SA_SEED_SET["$p"]=1; done
  for p in $SA_EXAMPLES; do SA_EXAMPLE_LIST+=("$p"); done
  for g in "${SA_GATE_EXPR[@]}"; do SA_ALLOWED_GATES+=("$(norm_expr "$g")"); done
  SA_ALLOWED_GATES+=("$(norm_expr "_copier_operation != 'update' and SEED_EXAMPLES")")
  SA_ALLOWED_GATES+=("SEED_EXAMPLES")

  if [[ -n "$copier" && -f "$copier" ]]; then
    while IFS= read -r p; do
      [[ -z "$p" ]] && continue
      [[ "$p" == *'<:'* ]] && continue
      SA_SEED_SET["${p#/}"]=1
    done < <(yaml_list _skip_if_exists "$copier")
    while IFS=$'\t' read -r cond path; do
      [[ -z "$path" ]] && continue
      SA_GATED_LIST+=("$path")
      if [[ "$cond" == *_copier_operation* ]]; then SA_EXAMPLE_LIST+=("$path"); fi
      if expr="$(negate_gate "$cond")"; then SA_ALLOWED_GATES+=("$(norm_expr "$expr")"); fi
    done < <(exclude_gates "$copier")
  fi

  while read -r gate _ path; do
    [[ -z "$gate" || "$gate" == '#'* || "$gate" == always ]] && continue
    if [[ "$path" == '{L}'* ]]; then
      SA_GATED_LIST+=("manuscript${path#\{L\}}" "library${path#\{L\}}")
    else
      SA_GATED_LIST+=("$path")
    fi
  done <<< "$SA_PATHS"
  SA_GATED_LIST+=(manuscript library)

  while read -r s g m; do
    [[ -z "$s" ]] && continue
    [[ "$g" != always ]] && SA_GATED_LIST+=(".claude/skills/$s")
    for p in $(modes_list "$m"); do SA_GATED_LIST+=(".claude/skills/$s/$p"); done
  done <<< "$SA_SKILLS"
  for s in $SA_MODED_STANDARDS; do
    for p in $SA_MODE_FILES; do SA_GATED_LIST+=("standards/$s/$p"); done
  done
}

is_seed() { [[ -n "${SA_SEED_SET[$1]:-}" ]]; }

is_example() { # under a seed-once example path
  local e
  for e in "${SA_EXAMPLE_LIST[@]}"; do
    [[ "$1" == "$e" || "$1" == "$e"/* ]] && return 0
  done
  return 1
}

# An index file: a CONTEXT.md or CLAUDE.md whose folder holds a gated descendant.
is_index_file() {
  local base="${1##*/}" dir g
  [[ "$base" == CONTEXT.md || "$base" == CLAUDE.md ]] || return 1
  if [[ "$1" == */* ]]; then dir="${1%/*}"; else dir=""; fi
  for g in "${SA_GATED_LIST[@]}"; do
    if [[ -z "$dir" ]]; then return 0; fi
    [[ "$g" == "$dir"/* ]] && return 0
  done
  return 1
}

is_root_spine() {
  local g
  [[ -n "${SA_SPINE_EXACT[$1]:-}" ]] && return 0
  for g in $SA_ROOT_SPINE_GLOBS; do
    # shellcheck disable=SC2053  # the right-hand side is a glob on purpose
    [[ "$1" == $g ]] && return 0
  done
  return 1
}

# spine_kind REL → prints root | seed | example | index, or returns 1 for a shared file.
spine_kind() {
  if is_root_spine "$1"; then echo root; return 0; fi
  if is_seed "$1"; then echo seed; return 0; fi
  if is_example "$1"; then echo example; return 0; fi
  if is_index_file "$1"; then echo index; return 0; fi
  return 1
}

is_allowed_gate() {
  local e g
  e="$(norm_expr "$1")"
  for g in "${SA_ALLOWED_GATES[@]}"; do [[ "$e" == "$g" ]] && return 0; done
  return 1
}

# ── A rendered tree's answers, and the gate evaluator ────────────────────────

A_DOC_TYPE=""; A_PROPOSAL=false; A_REFS=false; A_SENSITIVE=false; A_WB=false
A_CONLANG=false; A_SEED=true; A_FAMILIES=""; A_CLIENTS=""
# The store and the provider (DESIGN.md D50, D53), as a tree's answers make them: a record
# without DATA_STORE (made before v0.5.0) is repo; one without DATA_PROVIDER maps a recorded
# INCLUDE_DRIVE_SYNC, true to google-drive and anything else to none. Any other value is kept
# as recorded, so a gate's equality test fails on it. The layout answers are asked only under
# external, so they are empty under repo: A_AREA, A_SLUG and the four kind folders.
A_STORE=repo; A_PROVIDER=none; A_AREA=""; A_SLUG=""
A_KIND_DOCS=""; A_KIND_PHOTOS=""; A_KIND_AUDIO=""; A_KIND_VIDEOS=""

answer_value() { # $1 = key, $2 = answers file → raw value, unquoted
  awk -v key="$1" '
    $0 ~ "^" key ":" {
      v = $0; sub("^" key ":[ \t]*", "", v); sub(/[ \t]+$/, "", v)
      if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2)
      print v; exit
    }' "$2" 2>/dev/null
}

# Every value of a list answer (a multiselect such as BUSINESS_FAMILIES), one per line. Copier
# writes a block list (`KEY:` then `- value` lines); a flow list (`KEY: [a, b]`) is read too.
answer_list() { # $1 = key, $2 = answers file
  awk -v key="$1" '
    $0 ~ "^" key ":" {
      v = $0; sub("^" key ":[ \t]*", "", v)
      if (v ~ /^\[/) { gsub(/[][ \t"\047]/, "", v); n = split(v, a, ","); for (i = 1; i <= n; i++) if (a[i] != "") print a[i]; exit }
      on = 1; next
    }
    on && /^[ \t]*- / { v = $0; sub(/^[ \t]*- [ \t]*/, "", v); gsub(/["\047]/, "", v); print v; next }
    on { exit }' "$2" 2>/dev/null
}

load_answers() { # $1 = answers file. Returns 1 if absent or carries no DOC_TYPE.
  local f="$1" v
  [[ -f "$f" ]] || return 1
  A_DOC_TYPE="$(answer_value DOC_TYPE "$f")"
  [[ -n "$A_DOC_TYPE" ]] || return 1
  bool() { case "$(answer_value "$1" "$f")" in true|True|yes) echo true ;; *) echo "${2:-false}" ;; esac; }
  A_PROPOSAL=$(bool INCLUDE_PROPOSAL); A_REFS=$(bool INCLUDE_REFERENCES)
  A_SENSITIVE=$(bool INCLUDE_SENSITIVE_CONTENT); A_WB=$(bool INCLUDE_WORLDBUILDING)
  A_CONLANG=$(bool INCLUDE_CONLANG)
  v="$(answer_value DATA_STORE "$f")"; A_STORE="${v:-repo}"
  A_PROVIDER="$(answer_value DATA_PROVIDER "$f")"
  if [[ -z "$A_PROVIDER" ]]; then
    if [[ "$(bool INCLUDE_DRIVE_SYNC)" == true ]]; then A_PROVIDER=google-drive; else A_PROVIDER=none; fi
  fi
  A_AREA="$(answer_value DATA_AREA "$f")"; A_SLUG="$(answer_value DATA_SLUG "$f")"
  A_KIND_DOCS="$(answer_value DATA_KIND_DOCS "$f")"; A_KIND_PHOTOS="$(answer_value DATA_KIND_PHOTOS "$f")"
  A_KIND_AUDIO="$(answer_value DATA_KIND_AUDIO "$f")"; A_KIND_VIDEOS="$(answer_value DATA_KIND_VIDEOS "$f")"
  v="$(answer_value SEED_EXAMPLES "$f")"
  case "$v" in false|False|no) A_SEED=false ;; *) A_SEED=true ;; esac
  A_FAMILIES=""
  if [[ "$A_DOC_TYPE" == business ]]; then
    A_FAMILIES="$(answer_list BUSINESS_FAMILIES "$f" | tr '\n' ' ')"
    A_FAMILIES="${A_FAMILIES% }"
    [[ -n "$A_FAMILIES" ]] || A_FAMILIES="$SA_FAMILIES_DEFAULT"
  fi
  # No AGENT_CLIENTS key (a project generated before D47) or an empty list: Claude Code only.
  A_CLIENTS="$(answer_list AGENT_CLIENTS "$f" | tr '\n' ' ')"
  A_CLIENTS="${A_CLIENTS% }"
  return 0
}

content_layer() { [[ "$A_DOC_TYPE" == business ]] && echo library || echo manuscript; }

has_client() { [[ " $A_CLIENTS " == *" $1 "* ]]; }

gate_true() { # $1 = gate in the catalogue vocabulary
  local atom IFS='&'
  for atom in $1; do
    case "$atom" in
      always|optional) ;;
      theology|fiction|business) [[ "$A_DOC_TYPE" == "$atom" ]] || return 1 ;;
      books)     [[ "$A_DOC_TYPE" != business ]] || return 1 ;;
      wb)        [[ "$A_DOC_TYPE" == fiction && "$A_WB" == true ]] || return 1 ;;
      conlang)   [[ "$A_DOC_TYPE" == fiction && "$A_CONLANG" == true ]] || return 1 ;;
      refs)      [[ "$A_REFS" == true ]] || return 1 ;;
      proposal)  [[ "$A_DOC_TYPE" != business && "$A_PROPOSAL" == true ]] || return 1 ;;
      sensitive) [[ "$A_DOC_TYPE" != business && "$A_SENSITIVE" == true ]] || return 1 ;;
      drive)     [[ "$A_DOC_TYPE" == business && "$A_PROVIDER" == google-drive && "$A_STORE" == repo ]] || return 1 ;;
      # The data root (DESIGN.md D50): each tests the store by equality, as copier.yml does.
      ext)       [[ "$A_STORE" == external ]] || return 1 ;;
      biz-ext)   [[ "$A_DOC_TYPE" == business && "$A_STORE" == external ]] || return 1 ;;
      prop-ext)  [[ "$A_DOC_TYPE" != business && "$A_PROPOSAL" == true && "$A_STORE" == external ]] || return 1 ;;
      fam-*)     [[ "$A_DOC_TYPE" == business && " $A_FAMILIES " == *" ${atom#fam-} "* ]] || return 1 ;;
      seed)      [[ "$A_SEED" == true ]] || return 1 ;;
      # The other coding agents (DESIGN.md D47, Section 3.5): AGENT_CLIENTS, which every variant asks.
      agents)    [[ -n "${A_CLIENTS// /}" ]] || return 1 ;;
      agents-md) has_client codex || has_client opencode || return 1 ;;
      gemini-md) has_client gemini-cli || has_client antigravity || return 1 ;;
      cl-*)      has_client "${atom#cl-}" || return 1 ;;
      *) return 1 ;;
    esac
  done
  return 0
}

# ── Files ────────────────────────────────────────────────────────────────────

# Every file under DIR, relative to it, NUL-separated: git-tracked plus untracked-unignored
# when DIR is inside a work tree (the file just written is the one that most needs checking),
# a plain walk otherwise. .git is never listed.
list_files0() { # $1 = dir
  local dir="$1" top rel
  if top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" && [[ "$(cd "$dir" && pwd -P)" != "$(cd "$top" && pwd -P)"/.git* ]]; then
    { git -C "$dir" ls-files -z --full-name -- . ; git -C "$dir" ls-files -z --others --exclude-standard --full-name -- . ; } \
      | { rel="$(cd "$dir" && pwd -P)"; rel="${rel#"$(cd "$top" && pwd -P)"}"; rel="${rel#/}"
          while IFS= read -r -d '' f; do
            [[ -n "$rel" ]] && f="${f#"$rel"/}"
            [[ -e "$dir/$f" ]] && printf '%s\0' "$f"
          done; } | sort -zu
  else
    (cd "$dir" && find . -name .git -prune -o -type f -print0 | sed -z 's#^\./##' | sort -z)
  fi
}

# ── Rendering ────────────────────────────────────────────────────────────────

SA_COPIER=()
copier_init() {
  if [[ -n "${COPIER_CMD:-}" ]]; then
    read -r -a SA_COPIER <<< "$COPIER_CMD"
  elif command -v uvx >/dev/null 2>&1; then
    SA_COPIER=(uvx copier)
  elif command -v copier >/dev/null 2>&1; then
    SA_COPIER=(copier)
  else
    die "neither uvx nor copier is on PATH — nothing can render (install uv, or set COPIER_CMD)"
  fi
}

# The same housekeeping stays off for every git the audits start indirectly, Copier's own
# included: an update commits in a temporary copy, a background gc started there can still be
# writing when Copier deletes it, and the update fails ('OSError: Directory not empty' on
# copier._main.new_copy.*). Git reads GIT_CONFIG_COUNT pairs from the environment; appended once.
if [[ -z "${SA_GIT_HOUSEKEEPING_OFF:-}" ]]; then
  _sa_n="${GIT_CONFIG_COUNT:-0}"
  export "GIT_CONFIG_KEY_${_sa_n}=gc.auto" "GIT_CONFIG_VALUE_${_sa_n}=0"
  export "GIT_CONFIG_KEY_$((_sa_n + 1))=maintenance.auto" "GIT_CONFIG_VALUE_$((_sa_n + 1))=false"
  export GIT_CONFIG_COUNT=$((_sa_n + 2)) SA_GIT_HOUSEKEEPING_OFF=1
  unset _sa_n
fi

# Every git the audits start, Copier's included, reads no global or system configuration, on a
# laptop and in CI alike (the runner's /etc/gitconfig, with safe.directory '*' and git-lfs's
# filter, is hidden too). A machine's global and system files (an LFS filter marked required,
# core.autocrlf, merge.conflictStyle, a global ignore rule) change what a scratch commit stores,
# how a conflict is marked and what check-ignore says, so a local run could pass where CI fails,
# or the reverse. GIT_CONFIG_GLOBAL=/dev/null is git's own empty level: no file to create or
# remove, and `git config --global` fails rather than writing one; an inherited value is
# replaced, as no audit sets one. Without a global file git still reads its default excludes and
# attributes files under $XDG_CONFIG_HOME/git, so two pairs point core.excludesFile and
# core.attributesFile at /dev/null: they rank above a repository's own config (no audit sets
# either key there) and below a -c option. XDG_CONFIG_HOME itself is left alone: uv, Copier and
# scrub.sh read their own settings under it. Appended once, after the housekeeping pairs.
if [[ -z "${SA_GIT_ISOLATED:-}" ]]; then
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  _sa_n="${GIT_CONFIG_COUNT:-0}"
  export "GIT_CONFIG_KEY_${_sa_n}=core.excludesFile" "GIT_CONFIG_VALUE_${_sa_n}=/dev/null"
  export "GIT_CONFIG_KEY_$((_sa_n + 1))=core.attributesFile" "GIT_CONFIG_VALUE_$((_sa_n + 1))=/dev/null"
  export GIT_CONFIG_COUNT=$((_sa_n + 2)) SA_GIT_ISOLATED=1
  unset _sa_n
fi

# ── The audits' own Python ───────────────────────────────────────────────────
#
# "X.Y" of an interpreter on stdout; status 1, and nothing, where it does not run.
sa_py_version() { # $1 = interpreter
  local v
  v="$("$1" -c 'import sys; print("%d.%d" % sys.version_info[:2])' 2>/dev/null)" || return 1
  [[ "$v" =~ ^[0-9]+\.[0-9]+$ ]] || return 1
  printf '%s\n' "$v"
}
# True where version $1 (X.Y) is older than $2 (X.Y; SA_PYTHON_MIN by default).
sa_py_older() { # $1 = X.Y, $2 = X.Y
  local a="$1" b="${2:-$SA_PYTHON_MIN}"
  [[ "$a" =~ ^[0-9]+\.[0-9]+$ && "$b" =~ ^[0-9]+\.[0-9]+$ ]] || return 1
  (( 10#${a%%.*} < 10#${b%%.*} || (10#${a%%.*} == 10#${b%%.*} && 10#${a#*.} < 10#${b#*.}) ))
}

# The pin. Every audit runs python3 itself (the resolver, the permissions script, the update
# script's self-test, the JSON and TOML readers), and uvx runs Copier, with the update script
# inside it, on UV_PYTHON. On a Python older than SA_PYTHON_MIN each of those refuses to run, by
# design, so every finding would be the interpreter's and none the template's: refuse once, here,
# loudly, before anything runs. uv prefers a managed interpreter over python3, so an unpinned uvx
# can resolve Copier on an old managed Python (9.3.1 on 3.8, below the floor): CI sets UV_PYTHON
# to a version; locally it is pinned to python3. A UV_PYTHON that is a version, a path or any
# request uv can find without a download is judged too; one uv would download is uv's to fetch.
# SA_PYTHON_PINNED keeps a child process from judging the same pair again.
sa_python_pin() {
  local py v req want
  py="$(command -v python3 2>/dev/null || true)"
  [[ "${SA_PYTHON_PINNED:-}" != "$py|${UV_PYTHON:-}" || -z "$py" ]] || return 0
  if [[ -n "$py" ]]; then
    v="$(sa_py_version "$py")" || die "python3 ($py) does not run, so nothing ran"
    if sa_py_older "$v"; then
      die "python3 is Python $v ($py), and the audits need Python $SA_PYTHON_MIN or later: the minimum of the project's tools, of the update script and of every shown Copier command ($SA_UVX_COPIER …), each of which refuses an older Python. Nothing ran. Upgrade to Python $SA_PYTHON_MIN (or put it first on PATH; CI's setup-python steps name it) and run again."
    fi
  fi
  if [[ -n "${UV_PYTHON:-}" ]]; then
    req="$UV_PYTHON"; want=""
    if [[ "$req" =~ ^([0-9]+\.[0-9]+)(\.[0-9]+)?$ ]]; then want="${BASH_REMATCH[1]}"
    elif [[ "$req" == */* && -x "$req" ]]; then want="$(sa_py_version "$req" || true)"
    elif command -v uv >/dev/null 2>&1; then
      want="$(UV_PYTHON_DOWNLOADS=never uv python find "$req" 2>/dev/null || true)"
      [[ -z "$want" ]] || want="$(sa_py_version "$want" || true)"
    fi
    if [[ -n "$want" ]] && sa_py_older "$want"; then
      die "UV_PYTHON is '$req' (Python $want), so uvx would run Copier, and the update script inside it, on a Python older than $SA_PYTHON_MIN, where that script refuses to run. Nothing ran. Unset UV_PYTHON, or set it to $SA_PYTHON_MIN or later, and run again."
    fi
  elif [[ -n "$py" ]]; then
    UV_PYTHON="$py"
    export UV_PYTHON
  fi
  SA_PYTHON_PINNED="$py|${UV_PYTHON:-}"
  export SA_PYTHON_PINNED
}
sa_python_pin

# The loud message an older Python earns (the maintainer's decision of 23/10/2026): a command
# refuses and a hook warns, each saying it did not run (or work) because this is Python A.B and
# it needs SA_PYTHON_MIN or later, and asking for an upgrade. SA_LOUD_DEF defines unloud(text,
# old, need), the list of what a text lacks of it (nothing when it is loud: the Python it runs on,
# the minimum, that it did not run, the word upgrade, in any letter case, and no traceback);
# tooling-smoke.sh's judges and update-test.sh's check 100 read it. sa_loud_lacks prints that
# list for a file, comma-separated.
SA_LOUD_DEF='
import re
import sys


def unloud(text, old, need):
    t = " ".join(text.lower().split())
    miss = []
    if not re.search(r"python[ 3]*(?:is )?" + re.escape(old) + r"(?![0-9])", t):
        miss.append("the Python it runs on (Python %s)" % old)
    if not re.search(re.escape(need) + r"(?:\.[0-9]+)? or (?:later|newer)", t):
        miss.append("the minimum (%s or later)" % need)
    if not re.search(r"did(?: not|n.t) (?:run|work)", t):
        miss.append("that it did not run")
    if "upgrade" not in t:
        miss.append("the word upgrade")
    if "traceback (most recent call last)" in t or "syntaxerror" in t:
        miss.append("no traceback (it printed one)")
    return miss
'
sa_loud_lacks() { # $1 = file, $2 = the older Python's X.Y
  python3 -I -c "$SA_LOUD_DEF"'
print(", ".join(unloud(open(sys.argv[1], errors="replace").read(), sys.argv[2], sys.argv[3])))' "$1" "$2" "$SA_PYTHON_MIN"
}

# An interpreter older than SA_PYTHON_MIN, for the checks that prove every tool refuses one
# loudly (tooling-smoke.sh checks 73–81, update-test.sh checks 100–101). SA_OLD_PYTHON names one
# (CI installs one); otherwise the newest Python
# 3.N below the minimum, down to 3.8 (the oldest grammar the tools must still parse), as
# python3.N on PATH or as uv finds it (never a download). Prints its path; status 1 and a reason
# on stdout where there is none. Testing installs belong under TMPDIR (UV_PYTHON_INSTALL_DIR
# there), never in the home folder.
sa_old_python() {
  local c v n major="${SA_PYTHON_MIN%%.*}" minor="${SA_PYTHON_MIN#*.}"
  if [[ -n "${SA_OLD_PYTHON:-}" ]]; then
    v="$(sa_py_version "$SA_OLD_PYTHON" || true)"
    if [[ -n "$v" ]] && sa_py_older "$v" && ! sa_py_older "$v" 3.8; then printf '%s\n' "$SA_OLD_PYTHON"; return 0; fi
    printf 'SA_OLD_PYTHON (%s) is not a Python from 3.8 to below %s\n' "$SA_OLD_PYTHON" "$SA_PYTHON_MIN"; return 1
  fi
  for (( n = 10#$minor - 1; n >= 8; n-- )); do
    for c in "$(command -v "python$major.$n" 2>/dev/null || true)" \
             "$(command -v uv >/dev/null 2>&1 && env -u UV_PYTHON UV_PYTHON_DOWNLOADS=never uv python find "$major.$n" 2>/dev/null || true)"; do
      [[ -n "$c" ]] || continue
      [[ "$(sa_py_version "$c" || true)" == "$major.$n" ]] && { printf '%s\n' "$c"; return 0; }
    done
  done
  printf 'no Python from 3.8 to below %s here (python3.N on PATH, or uv python find; SA_OLD_PYTHON names one)\n' "$SA_PYTHON_MIN"
  return 1
}

sa_git() { # $1 = dir, then git arguments — with an identity, so CI needs no global config
  # Automatic housekeeping stays off: a commit can start a background gc or maintenance run that
  # packs and prunes loose objects while parallel Copier clones are still copying them from this
  # repository ('fatal: failed to copy file to …/.git/objects/…' on the runner's newer git).
  local d="$1"; shift
  git -C "$d" -c user.name='syntek-author audit' -c user.email='audit@example.com' \
    -c commit.gpgsign=false -c init.defaultBranch=main \
    -c gc.auto=0 -c maintenance.auto=false "$@"
}

# Copy a working tree (uncommitted work included, .gitignore honoured as a commit would) to
# DEST and commit it, so `--vcs-ref=HEAD` renders exactly what is on disk (SB rule 17).
sa_snapshot() { # $1 = source repo, $2 = dest
  command -v rsync >/dev/null 2>&1 || die "rsync is not installed"
  rm -rf "$2"; mkdir -p "$2"
  rsync -a --exclude '.git' "$1/" "$2/" || return 1
  sa_git "$2" init -q && sa_git "$2" add -A && sa_git "$2" commit -q -m 'audit snapshot' || return 1
}

# The answers every render passes: the four questions with no default, and DOC_TYPE.
SA_RENDER_NAME="Probe Project"
SA_RENDER_DESCRIPTION="A probe project rendered by the audit suite to prove the template generates end to end."
SA_RENDER_AUTHOR="Ada Example"
SA_RENDER_DATE="01/01/2027"

sa_render() { # $1 = template, $2 = dest, $3 = DOC_TYPE, then extra copier arguments
  local src="$1" dest="$2" doc="$3"; shift 3
  [[ ${#SA_COPIER[@]} -gt 0 ]] || copier_init
  "${SA_COPIER[@]}" copy --trust --defaults --vcs-ref=HEAD \
    --data "PROJECT_NAME=$SA_RENDER_NAME" \
    --data "PROJECT_DESCRIPTION=$SA_RENDER_DESCRIPTION" \
    --data "AUTHOR_NAME=$SA_RENDER_AUTHOR" \
    --data "DATE=$SA_RENDER_DATE" \
    --data "DOC_TYPE=$doc" \
    "$@" "$src" "$dest" </dev/null
}

sa_update() { # $1 = project dir, then extra copier arguments
  local proj="$1"; shift
  [[ ${#SA_COPIER[@]} -gt 0 ]] || copier_init
  (cd "$proj" && "${SA_COPIER[@]}" update --trust --defaults --vcs-ref=HEAD \
     --answers-file "$SA_ANSWERS_FILE" "$@" </dev/null)
}

# A Python that imports Jinja2 and PyYAML, the two Copier renders with: python3 when it has
# them, otherwise Copier's own environment through uvx. Returns 1 when neither is reachable.
SA_JPY=()
sa_jinja_init() {
  [[ ${#SA_JPY[@]} -gt 0 ]] && return 0
  if python3 -c 'import jinja2, yaml' >/dev/null 2>&1; then SA_JPY=(python3)
  elif command -v uvx >/dev/null 2>&1 && uvx --from copier python -c 'import jinja2, yaml' >/dev/null 2>&1; then
    SA_JPY=(uvx --from copier python)
  else
    return 1
  fi
}

# ── The fixture template ─────────────────────────────────────────────────────
#
# A minimal template with the real repository's shape: the house delimiters, the named answers
# file, the D17 seeds, the copy-only examples, one variant gate, and the D35 guard — the
# previous answers read through _external_data, DOC_TYPE's validator and the option-off
# message — so every integration self-test also proves it tolerates the MissingFileWarning
# a fresh copy prints. Its .mcp.json and .agents/mcp_config.json are the real template's bytes
# ($SA_MCP_SHARED, D54), so a self-test meets the two servers as a project does. The integration
# tests' self-tests run their whole flow against it, so the harness is proven independently of
# the real template's state — which, mid-build, may not render at all.

sa_fixture_template() { # $1 = dest (created, git-initialised and committed)
  local t="$1" d
  rm -rf "$t"; mkdir -p "$t/template"
  cat > "$t/copier.yml" <<'EOF'
_min_copier_version: "9.6.0"
_subdirectory: template
_answers_file: .copier-answers.syntek-author.yml
_external_data:
  prev: .copier-answers.syntek-author.yml
_message_before_update: |
  Before you answer: turning an option off deletes every file it generated, seeds included.
    INCLUDE_PROPOSAL=false
    INCLUDE_WORLDBUILDING=false
    INCLUDE_CONLANG=false
    INCLUDE_REFERENCES=false
    INCLUDE_SENSITIVE_CONTENT=false
    DATA_PROVIDER other than google-drive, or DATA_STORE external
    DATA_STORE=repo
    BUSINESS_FAMILIES, a family unticked
  From v0.6.0 the template writes its user guide under how-to/ and keeps it read-only (D56).
_templates_suffix: ""
_envops:
  variable_start_string: "<%"
  variable_end_string: "%>"
  block_start_string: "<:"
  block_end_string: ":>"
  comment_start_string: "<~"
  comment_end_string: "~>"
  keep_trailing_newline: true
_exclude:
  - .git
  - "<: if not (DOC_TYPE != 'business') :>/manuscript<: endif :>"
  - "<: if not (DOC_TYPE == 'business') :>/library<: endif :>"
  - "<: if not (DOC_TYPE == 'theology') :>/planning/src/arguments<: endif :>"
  - "<: if _copier_operation == 'update' or not SEED_EXAMPLES :>/manuscript/src/01-example-chapter<: endif :>"
  - "<: if _copier_operation == 'update' or not SEED_EXAMPLES :>/planning/src/units/01-example-chapter.md<: endif :>"
  - "<: if _copier_operation == 'update' or not SEED_EXAMPLES :>/planning/src/arguments/01-example-chapter.md<: endif :>"
  - "<: if _copier_operation == 'update' or not SEED_EXAMPLES :>/library/src/business/drafts/example-proposal<: endif :>"
  - "<: if _copier_operation == 'update' or not SEED_EXAMPLES :>/planning/src/units/example-proposal.md<: endif :>"
  - "<: if _copier_operation == 'update' :>/AGENTS.md<: endif :>"
  - "<: if _copier_operation == 'update' :>/GEMINI.md<: endif :>"
  - "<: if _copier_operation == 'update' :>/.agents/skills<: endif :>"
  - "<: if _copier_operation == 'update' :>/.agents/mcp_config.json<: endif :>"
  - "<: if _copier_operation == 'update' :>/.codex/config.toml<: endif :>"
  - "<: if _copier_operation == 'update' :>/opencode.json<: endif :>"
  - "<: if _copier_operation == 'update' :>/.codex<: endif :>"
  - "<: if _copier_operation == 'update' :>/.agents<: endif :>"
_preserve_symlinks: true
_skip_if_exists:
  - /README.md
  - /CONTEXT.md
  - /.gitignore
  - /.mcp.json
  - /.claude/CLAUDE.md
  - /.claude/CONTEXT.md
  - /.claude/MEMORY.md
  - /.claude/settings.json
  - /.claude/skills/CONTEXT.md
  - /.claude/skills/CLAUDE.md
  - /.claude/hooks/CONTEXT.md
  - /.claude/hooks/CLAUDE.md
  - /standards/style/style-sheet.md
  - /standards/style/voice-notes.md
  - /standards/style/terminology.md
  - /AGENTS.md
  - /GEMINI.md
  - /.agents/skills
  - /.agents/mcp_config.json
  - /.codex/config.toml
  - /opencode.json
PROJECT_NAME:
  type: str
PROJECT_DESCRIPTION:
  type: str
AUTHOR_NAME:
  type: str
DATE:
  type: str
DOC_TYPE:
  type: str
  choices: [theology, fiction, business]
  validator: "<: if (_external_data.prev.DOC_TYPE | default(DOC_TYPE, true)) != DOC_TYPE :>DOC_TYPE cannot change on update.<: endif :>"
SEED_EXAMPLES:
  type: bool
  default: true
# BEGIN fixture agent questions
AGENT_CLIENTS:
  type: str
  multiselect: true
  choices: [codex, gemini-cli, antigravity, opencode]
  default: "<% (_external_data.prev.AGENT_CLIENTS | select('in', ['codex', 'gemini-cli', 'antigravity', 'opencode']) | list | tojson) if (_external_data.prev.get('AGENT_CLIENTS') is sequence and _external_data.prev.get('AGENT_CLIENTS') is not string) else ('[]' if _external_data.prev.get('_commit') else '[codex, gemini-cli, antigravity, opencode]') %>"
OPENCODE_MODEL:
  type: str
  default: fixture-model
  when: "<% 'opencode' in AGENT_CLIENTS %>"
# END fixture agent questions
EOF
  cd "$t/template" || return 1
  mkdir -p .claude/skills/run-workflow .claude/skills/grilling .claude/hooks .claude/rules/syntek-author standards/style \
    manuscript/src/01-example-chapter library/src/business/drafts/example-proposal \
    planning/src/units planning/src/arguments
  printf '<%% _copier_answers|to_nice_yaml -%%>\n' > "$SA_ANSWERS_FILE"
  printf '# <%%PROJECT_NAME%%>\n\nA fixture project.\n' > README.md
  printf '# CONTEXT.md — <%%PROJECT_NAME%%>\n' > CONTEXT.md
  printf 'build/\n' > .gitignore
  printf '%s' "$SA_MCP_SHARED" > .mcp.json
  printf '# CLAUDE.md — <%%PROJECT_NAME%%>\n\n## 3. Project-specific rules\n' > .claude/CLAUDE.md
  for d in .claude .claude/skills .claude/hooks manuscript/src library/src planning/src/units; do
    printf '# CONTEXT.md — %s/\n' "$d" > "$d/CONTEXT.md"
  done
  for d in .claude/skills .claude/hooks manuscript/src library/src planning/src/units; do
    printf '@./CONTEXT.md\n\n# CLAUDE.md — %s/\n' "$d" > "$d/CLAUDE.md"
  done
  printf '# MEMORY.md — <%%PROJECT_SLUG%%>\n\n## Facts\n\n_No entries yet._\n' > .claude/MEMORY.md
  printf '{"model": "opus"}\n' > .claude/settings.json
  printf '# 01 — layout and routing\n\nTemplate-owned; updated by copier update.\n' > .claude/rules/syntek-author/01-layout-and-routing.md
  printf -- '---\nname: run-workflow\ndescription: Route a request to its workflow.\n---\n\n# Skill: run-workflow (<%%PROJECT_NAME%%>)\n' > .claude/skills/run-workflow/SKILL.md
  # A moded skill, so an additive adoption has a mode file to write beside a kept SKILL.md.
  printf -- '---\nname: grilling\ndescription: Question a plan.\n---\n\n# Skill: Grilling (<%%PROJECT_NAME%%>)\n\n> **Mode.** Before step 1, read the doc-type mode file beside this one.\n' > .claude/skills/grilling/SKILL.md
  printf '# Grilling — theology mode\n' > .claude/skills/grilling/THEOLOGY.md
  printf '# Style sheet\n\n## Spelling\n' > standards/style/style-sheet.md
  printf '# Voice notes\n\n## Learned\n' > standards/style/voice-notes.md
  printf '# Terminology\n\n| Term | Meaning | Use | Avoid |\n|---|---|---|---|\n' > standards/style/terminology.md
  printf '# The example chapter\n' > manuscript/src/01-example-chapter/01-example-chapter.md
  printf '\\documentclass{article}\n' > library/src/business/drafts/example-proposal/example-proposal.tex
  printf '# Example chapter brief\n' > planning/src/units/01-example-chapter.md
  printf '# Example proposal brief\n' > planning/src/units/example-proposal.md
  printf '# Example argument map\n' > planning/src/arguments/01-example-chapter.md
  printf 'help:\n\t@echo help\n' > Makefile
  # The other coding agents (D47, D48): token-free copy-only entrypoints, the client settings,
  # a real .agents/ folder holding the skills link and Antigravity's MCP file, the bridge
  # (template-owned, always shipped) and a rule whose Section 4 renders the clients chosen.
  mkdir -p .codex .agents
  printf '# AGENTS.md\n\nRead every .claude/syntek-*-agents.md present before working.\n' > AGENTS.md
  printf '# GEMINI.md\n\nRead every .claude/syntek-*-agents.md present before working.\n' > GEMINI.md
  printf "project_doc_fallback_filenames = ['CLAUDE.md']\n" > .codex/config.toml
  printf '{"model": "local/<%%OPENCODE_MODEL%%>"}\n' > opencode.json
  ln -s "$SA_AGENTS_LINK_TARGET" .agents/skills
  printf '%s' "$SA_MCP_SHARED" > .agents/mcp_config.json
  printf '# Shared instructions for coding agents\n\nTemplate-owned.\n' > .claude/syntek-author-agents.md
  cat > .claude/rules/syntek-author/05-model-allocation.md <<'EOF'
# 05 — model allocation

## 1. The two tiers
<: if AGENT_CLIENTS | length > 0 :>
## 4. Other coding agents

| Client | Model |
|---|---|
<: if 'codex' in AGENT_CLIENTS :>| Codex | Codex's own default |
<: endif :><: if 'gemini-cli' in AGENT_CLIENTS :>| Gemini CLI | Gemini CLI's own default |
<: endif :><: if 'antigravity' in AGENT_CLIENTS :>| Antigravity | chosen in the app |
<: endif :><: if 'opencode' in AGENT_CLIENTS :>| OpenCode | `<%OPENCODE_MODEL%>` |
<: endif :><: endif :>
EOF
  cd - >/dev/null || return 1
  sa_git "$t" init -q && sa_git "$t" add -A && sa_git "$t" commit -q -m 'fixture template'
}

# ── The update report on a fixture (DESIGN.md D51, D52) ──────────────────────
#
# Gives a template repository (the fixture above, or a dummy sibling) the real
# migrations/family-update.py, the real family-shared update block of copier.yml (last in
# _migrations) and the real baseline task (last in _tasks, after a git init), plus a
# family-refresh.json of its own: $2 is the template's name, $3 the shared paths it refreshes.
# Each shared path gets its anchored _skip_if_exists line and its _exclude line gated on the
# update; a shared path the template does not hold yet is written token-free (a hook, 755).
# With $4 = mcp, that family-refresh.json also takes the real file's "mcp" key (D54), so the
# update runs the MCP lane against the fixture's .mcp.json and client files; without it the lane
# stays off, as it is for a v0.4.0 template. Commits nothing: the caller commits and tags.
SA_UPD_BEGIN='# BEGIN family-shared update (D48)'
SA_UPD_END='# END family-shared update (D48)'
sa_add_update() { # $1 = template repo, $2 = template name, $3 = shared paths, $4 = mcp (optional)
  local t="$1" name="$2" paths="$3" lane="${4:-}" p
  [[ -z "$lane" || "$lane" == mcp ]] || return 1
  mkdir -p "$t/migrations"
  cp "$SA_ROOT/migrations/family-update.py" "$t/migrations/family-update.py" || return 1
  grep -qF "$SA_UPD_END" "$SA_ROOT/copier.yml" || return 1
  for p in $paths; do
    [[ -e "$t/template/$p" ]] && continue
    mkdir -p "$(dirname "$t/template/$p")"
    case "$p" in
      *.sh) printf '#!/usr/bin/env bash\n# A shared hook, revision 1.\nexit 0\n' > "$t/template/$p"; chmod +x "$t/template/$p" ;;
      *)    printf -- '---\nname: %s\ndescription: A shared skill.\n---\n\n# Skill: %s\n\nRevision 1.\n' "$(basename "$(dirname "$p")")" "$(basename "$(dirname "$p")")" > "$t/template/$p" ;;
    esac
  done
  python3 - "$t/copier.yml" "$paths" <<'PY'
import sys
path, paths = sys.argv[1], sys.argv[2].split()
lines = open(path, encoding="utf-8").read().split("\n")
def after(key, new):
    i = lines.index(key)
    lines[i + 1:i + 1] = new
after("_exclude:", [f"  - \"<: if _copier_operation == 'update' :>/{p}<: endif :>\"" for p in paths])
after("_skip_if_exists:", [f"  - /{p}" for p in paths])
open(path, "w", encoding="utf-8").write("\n".join(lines))
PY
  { printf '_migrations:\n'
    awk -v b="$SA_UPD_BEGIN" -v e="$SA_UPD_END" '$0 == b { on = 1 } on { print } $0 == e { on = 0 }' "$SA_ROOT/copier.yml"
    printf '_tasks:\n  - command: "[ -d .git ] || git init --initial-branch=main"\n    when: "<%% _copier_operation == %s %%>"\n' "'copy'"
    grep -A1 -F 'migrations/family-update.py" baseline' "$SA_ROOT/copier.yml"
  } >> "$t/copier.yml"
  python3 - "$t/migrations/family-refresh.json" "$name" "$paths" "$lane" "$SA_ROOT/migrations/family-refresh.json" <<'PY'
import json, sys
data = {"format": 1, "template": sys.argv[2], "refresh": sys.argv[3].split(),
        "settings": {"hooks": {"UserPromptSubmit": [{"hooks": [{"type": "command",
            "command": "bash -c 'exec bash .claude/hooks/context-threshold-handoff.sh'", "timeout": 10}]}]},
                     "permissions": {"deny": [], "ask": []}}}
if sys.argv[4] == "mcp":
    data["mcp"] = json.load(open(sys.argv[5], encoding="utf-8"))["mcp"]
json.dump(data, open(sys.argv[1], "w", encoding="utf-8"), indent=2)
PY
}
