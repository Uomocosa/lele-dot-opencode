---
name: opencode-create-skill
description: Use when creating, editing or proposing a change to ANY skill or instruction file (SKILL.md, AGENTS.md, CLAUDE.md), also a one-line edit. Holds the rules every edit follows (general wording, no fixed numbers, nothing kept only in memory) and the full workflow for a new skill. ALWAYS evaluates existing alternatives before creating anything new. Enforces maximal generality so skills work across ANY project using this opencode setup.
---

# Create or edit a skill

## Every edit (new or existing skill)

Changing an existing skill needs only this section; the rest is for new skills.

1. **Global skills are general.** No repo names, domain terms, or examples and dates from one repo. Anything else is marked
   **(repo-specific)** when you propose it, and goes in that repo's own skills or `AGENTS.md`.
2. **Never only in memory.** A lasting preference goes in a skill or instruction file kept in git, so it reaches every PC.
3. **No hardcoded numbers**: global instructions, "No hardcoded numbers". The limit on plans waiting to be built may be one.
4. **One home per rule.** Search the other skills for the same rule or one that now contradicts it; point to it, don't copy it.
5. **Text that only some readers need** goes in `references/<topic>.md`, with one line in `SKILL.md` that says who reads it.
6. **Tools.** A skill where the agent has to decide something has a `## Tools` section. A tool is anything that gives useful context or
   lets the agent act: a command, code, a file, past data, another skill. Per tool: what it shows, when it is useful, and, if results are
   kept, where the past ones are and new ones go. The agent decides what to do with it.

## A new skill

1. **Look first (mandatory).** Search our own skills, then the community: `anthropics/skills`, `vercel-labs/skills`,
   `mattpocock/skills`, `obra/superpowers`. Open each match to confirm it exists and does what its name says. Tell the user the
   name, source, what it does, and whether it covers the need. A good one exists → recommend it and stop.
   Knowledge the model already has, or a tool's own `--help`, needs no skill.
2. **Design.** One skill = one domain. The `description` alone must tell an agent when to load it, in any project. Most important
   instructions first, then the workflow, one concrete example, common mistakes. Placeholders instead of names from one project:
   `{{project_name}}`, `{{module_name}}`, `{{project_root}}`; Python also `{{package}}`, Rust `{{crate}}`. Commands of the skill's own
   tool or language are written out; other project commands point to the repo's `AGENTS.md`.
   Skills that document one project's or our own code standards may name them.
3. **Name and place** (below), then write `<name>/SKILL.md`; long detail in `references/`, programs in `scripts/`.
4. **Check**: the frontmatter parses, `name` equals the folder name (lowercase, hyphens) and is unique across groups, every URL opens.
5. **Make it visible**: run `~/.claude/scripts/sync-opencode-skills.sh`; the project's `opencode.json` must allow it (below).

### Frontmatter

```yaml
---
name: skill-name
description: "Use when... Works with any project."
---
```

**Broken YAML silently removes the skill.** The usual cause is a colon followed by a space inside an unquoted value: quote the
value, or use a block scalar (`description: |`).

### Name and place

Global skills are grouped: `~/.config/opencode/skills/<group>/<name>/`. Permissions and the `skill` tool use the name only.

| Group | Holds | Claude Code sees it |
|---|---|---|
| `agnostic/` | useful in any project, any language | everywhere |
| `agents/` | running agents, workers and skills themselves | everywhere |
| `rust/`, `python/` | one language, and tools only its projects use | in projects of that language |

| Name | For |
|---|---|
| `definition-*` | language-agnostic definitions and pseudocode |
| `opencode-*` | opencode workflow and tooling |
| `*-rs`, `*-py`, `*-ts` | anything tied to one language, its crates and packages included |
| bare tool name | a tool or protocol that isn't tied to one language (`libp2p`, `freenet`) |

What only one project needs goes in that repo's `.opencode/skills/`, with a link in its `.claude/skills/` so Claude Code finds it.

### Permissions (opencode)

A project's `opencode.json` can choose which global skills are visible; the last matching rule wins. The name patterns work as
globs, a bare name needs its own line:

```json
{
  "permissions": [
    { "action": "skill", "resource": "*", "effect": "deny" },
    { "action": "skill", "resource": "*-rs", "effect": "allow" },
    { "action": "skill", "resource": "libp2p", "effect": "allow" }
  ]
}
```
