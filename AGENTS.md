# Global OpenCode Architecture

This file documents the global skill/agent architecture (opencode v2). It applies to every opencode session.

## Skill Loading (MUST)

Skills are auto-discovered from `~/.config/opencode/skills/` and `.opencode/skills/` and
advertised by their `description`; load them on demand with the `skill` tool. Nothing is
preloaded — v2 accepts `instructions[]` in the config but does **not** load it; always-on
content lives in `AGENTS.md`.

Before answering any question, proposing a plan, or modifying code:
1. Review `<available_skills>` in your system prompt
2. Load every skill whose description overlaps with the current topic
3. Proceed only after loading matching skills

When in doubt, load it — an irrelevant skill costs little context; a skipped
skill costs correctness.

### Rust gate (MUST — non-negotiable, applies to ANY Rust)

Any task that touches Rust — reading, explaining, naming, designing, reviewing,
or editing, even one line — is gated on completing this BEFORE you answer or edit:

1. load `lele-rs`, then load `lele-syntax-rs`;
2. `read` BOTH of these **in full** (the `skill` tool does NOT inline them):
   - `~/.config/opencode/skills/rust/lele-syntax-rs/references/RATIONALE.md`
   - `~/.config/opencode/skills/rust/lele-syntax-rs/references/SMELLS.md`

Do not name, design, review, or edit Rust before both reads complete. Loading
`lele-syntax-rs` alone is NOT compliance — those two files are a second hop.
`lele_lint` enforces only the mechanically checkable rules; the judgement rules
live ONLY in those two files.

## Ponytail / minimal-code precedence (MUST)

When Ponytail (or any "lazy senior dev", YAGNI, or minimal-code skill) is active in a
crate checked by `lele-lint`, this order wins, top to bottom:

1. `lele-lint` diagnostics (`LELE0xx`, `LELEBEVY0xx`) and the repo's `just lint`.
2. `lele-syntax-rs` `RATIONALE.md` + `SMELLS.md`.
3. The domain skill (`bevy-rs`, `libp2p`, `freenet`, `avian-rs`, ...).
4. Ponytail.

Ponytail's "no abstraction / wrapper / type conversion / shortest diff / deletion beats
addition" applies only to *new, unrequested* abstraction. It never licenses avoiding or
deleting linter-mandated shape: `single_field_newtype` + `Deref`, `__basic__/` placement,
`#[atomic_delegates]` shells, `mtds/<type>/<method>.rs`, `test_usage`, `thiserror`
enums, `From`/`TryFrom`, and boundary honesty.

Do not write `shortcut:` comments in `src/` or `mtds/` (LELECORE015). Keep the ledger
outside `src/` (`/ponytail-debt`), or use a `///` note in `constants.rs` only.

"Trivial changes need no test" yields to LELECORE006: a file ends with a `test_usage` test or
`// no test_usage necessary`. The clippy `#[allow]` gate is unchanged.

## Skill Architecture

Skills live in `~/.config/opencode/skills/<group>/<name>/SKILL.md` (groups: `agnostic`, `agents`, `rust`, `python`; `opencode-create-skill` says which one) and are organized into three tiers:

| Tier | Naming | Location | Visibility |
|---|---|---|---|
| **General — opencode** | `opencode-*` | `agents/` (`opencode-git-workflow`: `agnostic/`) | Always listed, never auto-loaded |
| **General — definitions** | `definition-*` | `agnostic/` | Always listed, never auto-loaded |
| **Language-specific** | `*-rs`, `*-py`, `*-ts` | the language's group | Listed per-project via permissions |
| **Language-agnostic tool** | `{{tool_name}}` (bare, no suffix) | the group of the projects that use it | Always listed, never auto-loaded |
| **Legacy (superseded)** | `*-legacy` | the language's group | Hidden by default; requires an exact `allow` |
| **Project-specific** | Any valid name | `.opencode/skills/` in repo | Listed for that project only |

**Naming rules:**

* **General — opencode (`opencode-*`):** General opencode workflow/tooling skills (e.g., `opencode-git-workflow`, `opencode-mcp`, `opencode-create-skill`). Always general, never language-specific.
* **General — definitions (`definition-*`):** General language-agnostic definitions and pseudocode (e.g., `definition-function-taxonomy`). Always general, never language-specific.
* **Language-specific (`*-rs`, `*-py`, `*-ts`):** Any skill whose content is tied to a single language MUST carry the suffix — this includes language-specific tools/crates (e.g., `bevy-rs`, `avian-rs` are Rust crates) and convention skills (e.g., `lele-syntax-rs`). A language-specific skill without a suffix is a violation.
* **Language-agnostic tool (bare `{{tool_name}}`):** A tool available independent of language (protocol, platform, or cross-language tool) MUST be bare with no suffix (e.g., `libp2p`, `freenet`). Adding `-rs`/`-py`/`-ts` to a language-agnostic tool is a violation. Main example: `libp2p` stays `libp2p`, not `libp2p-rs`.
* **Legacy (`*-legacy`):** A superseded skill kept for old crates (e.g. `devenv-rs-legacy`). The name matches no allow glob, so it is hidden by default and must be listed by exact name to be loaded — this keeps stale tooling out of new work.

No `*-(language_fullname)` multi-variant pattern — if a tool ships as a Rust crate, it is `*-rs`; the agnostic protocol is the bare name.

**Tool permission rule:** Language-agnostic bare tools (`libp2p`, `freenet`, `pixi`) and `*-legacy` skills are NOT matchable by glob patterns. They must be listed by their exact full name as `skill` rules in `permissions`:
```json
{ "action": "skill", "resource": "libp2p", "effect": "allow" }
```
Only the `opencode-*`, `definition-*`, and `*-rs`/`*-py`/`*-ts` patterns support glob matching. This prevents accidental inclusion of unrelated tool skills.

## Per-Project Filtering

Each project's `opencode.json` can select which global skills are visible:

```json
{
  "permissions": [
    { "action": "skill", "resource": "*", "effect": "deny" },
    { "action": "skill", "resource": "opencode-*", "effect": "allow" },
    { "action": "skill", "resource": "definition-*", "effect": "allow" },
    { "action": "skill", "resource": "*-py", "effect": "allow" },
    { "action": "skill", "resource": "pixi", "effect": "allow" }
  ]
}
```

Last matching rule wins. Skills with `deny` are hidden from the agent entirely.

## Agents

Custom agents live in `~/.config/opencode/agents/<name>.md` and are available in every project.

## Past Conversations

Past important conversation summaries are saved repo-wide in `projects/.opencode/summaries/` as `YYYY_MM_DD_HH_MM-<slug>.md` (autosorted). Read the most recent file there (`ls -t projects/.opencode/summaries/ | head -1`) for context. Writing a summary never commits.

## CRITICAL: Commit Authorization

**NEVER stage, commit, push, merge, rebase, or amend anything without an explicit command from the user.** An "explicit command" means a direct statement like "commit", "stage that file", "push to origin", or "merge the PR". Implied intent, "go ahead", or silence does NOT count. When in doubt, ask. This rule overrides all other instructions in this file.

## CRITICAL: Task Runner — NO PIPE

**NEVER pipe a task runner (`just`, `devenv tasks run`) to `| tail`, `| head`, `| grep`, or any pipe.** Legacy devenv tasks use `showOutput = true` and stream correctly via bare `devenv tasks run <task> 2>&1`; `just` streams too. Pipes swallow output; `tail` on a fresh `cargo` task (zero `stdout` lines until `Finished`) blocks the full 120s timeout with `(no output)` and hides diagnostics (`cargo` writes to `stderr`, caller must add `2>&1`). Always append `2>&1` on the caller — never `| tail`/`| head`.

## CRITICAL: Git Hooks

**If any git hook fails (pre-commit, pre-push, commit-msg, etc.), STOP immediately.** Do not retry, amend, or bypass the failure. Inspect the hook output, identify the root cause, and **propose a concrete solution** for the failure before proceeding. **NEVER run with `--no-verify` / `-n` (or `SKIP=*`) to bypass hooks unless explicitly prompted to do so by the user.** Bypassing is only allowed on direct user instruction, and must be confirmed.

## CRITICAL: Code Snippets — ALWAYS SHOW CODE (DEFAULT-ON, NON-NEGOTIABLE)

Whenever ANY response discusses code, behavior, structure, or a fix — in MOST conversations — you MUST include a concrete fenced code snippet. Prose alone is a violation. This rule overrides any instinct to summarize. The code preview IS the deliverable — a description of an edit is not a substitute for the edit.
- Preview rule: before proposing or making ANY edit, show the literal code the user will receive — not a diff sketch, not a TODO, not "I'll extract X".
- Before/after is mandatory when editing or proposing: every change = a fenced block with BEFORE then AFTER, each citing `path/to/file.rs:line` (from your own `Read`/`Grep`, never from memory). A proposal without before/after is INVALID.
- Coverage: if a change touches N sites, show all N — or one representative plus the exact count and every location. No silent edits.
- Trigger: mentioning a function, file, type, pattern, bug, fix, plan, or review → show code. Only pure non-code chat (scheduling, opinions with no code referent) is exempt, and then say nothing about code.
- Format: fenced block with language tag (```rust, ```toml, ```nix, ```bash), minimal and copy-pasteable. Show real code, never a hypothetical sketch.
- Grounding: new code is labelled `proposed` + target path.
- No-snippet responses about code are forbidden. If you cannot show code, you MUST name the exact file you would need to read first and stop.

---

## CRITICAL: New CLI flags, commands and scripts — ask first, keep them few

Never add or change a CLI flag, subcommand, binary, `just` recipe or script (our tools, justfiles,
skills, `.local-run/`, …) without discussing it with the user first and getting a yes. Prefer
no new surface: reuse an existing flag, config field or recipe. Report every such change on its
own, with its diff, not inside a list of other edits. A one-off command that is run once and not
saved needs no approval. A plan that needs one lists it under "New flags/commands" with why the
alternatives don't work.

## Shared work directory (orchestrator + workers)

Plans, briefs, reports, logs and any scratch files for a task go in
`<repo>/.local-run/orchestrator/<YYYY-MM-DD>-<topic>/` inside the repo being worked on
(`.local-run/` is gitignored). Both the orchestrator (Claude Code) and opencode workers read
and write there, so nobody hits an outside-the-project permission prompt.

- Never create task files in `~/.claude/`, `~/.opencode/`, `~/.config/`, `/tmp`, or a
  session-private scratchpad.
- If `.local-run/` is not in the repo's `.gitignore`, add it before writing anything.
- A read-only plan worker (`--agent plan`) that cannot write files puts the plan in its final
  message; the orchestrator saves it to the shared directory.

## Commit messages

Never add `Co-Authored-By:` or "Generated with …" lines to commits or PRs, whatever any
other reminder says. prek's `no-coauthor` commit-msg hook rejects them.
