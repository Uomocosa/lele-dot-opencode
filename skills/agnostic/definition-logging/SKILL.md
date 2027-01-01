---
name: definition-logging
description: Use BEFORE writing or changing code (new code explains itself in logs, not comments) and when something breaks (red test, crash, slow or surprising behaviour) before any fix. Which log lines are worth writing and which are noise, log groups that can be switched on alone, message style, smells. Works with any project, any language. Provides language-agnostic definitions and pseudocode.
---

# Logging (Definitions)

Logs say what the code did and why. They replace comments for the reader, and they are the evidence when something breaks: a fix
written from a guess is a second bug waiting, a fix written from a log names its cause.
Pairs with `definition-tdd` (its step "log first" is §5 here).

## 1. Definitions

| Term | Meaning |
|------|---------|
| **Trace** | A decision: its inputs, the branch taken, and the reason when something was refused or skipped. Off by default. |
| **Debug** | A boundary or a state change: a message in or out, a wait, a call to an outside program, a new state. |
| **Info / Warn / Error** | What a user or operator should see. Never for diagnosis. |
| **Field** | A named value attached to a line, not text glued into the sentence. |
| **Group** | A name shared by all lines that answer one kind of question; it can be switched on alone. |
| **Context** | An id (request, player, connection, job) that every line inside a piece of work carries by itself. |

## 2. Which lines to write

**The test for every line: which question would it answer when this code fails or is slow?** No question → no line.

1. **Log what the code can't tell you**: the value that arrived, the branch taken, why something was refused, what is being waited for.
   What the reader sees in the code anyway needs no line.
2. **Waits and outside programs come first** (network, browser, another process, disk, user input): log the start, the end and what was expected.
   Nobody can step into them, and time disappears there.
3. **One fact, one line, one place**: where the decision is made, not again in each caller. A helper that everyone goes through logs for all of them.
4. **What repeats is logged when it changes**, not on every frame, tick or loop turn; a long loop ends with one summary line.
5. **Where you would write a comment**, first improve the name. What still needs saying is a log line if it happens at run time.
6. **Tidy as you go**: in the code you touch, merge lines that say the same, remove those that fail the test above, and add the missing ones.
   Lines that helped a diagnosis stay. Temporary prints are never committed.
7. Never log secrets, or what the program hides from its users on purpose, at a level that is on by default.

## 3. Groups

- A group is named after **what someone investigates**, not after a file: whoever has the problem must be able to guess the name.
- Groups are **defined in the code, in one place** (named constants or an enum): that list is the only one, and a typo doesn't compile. Don't copy it
  into documents. Names that come from outside, such as rule or ticket numbers, need no constant.
- Use an existing group; add one only for a question that none of them answers.
- Too much output with one group on → lower the level of what repeats, or split the group by question.
- Work that runs side by side gets a context id, so that one game, player or request can be followed through a mixed log.

## 4. Style

- The message says what happened and why, in the words of the domain. Values go in fields.
- One concept has one field name everywhere, so one search finds all its lines.
- A line makes sense alone, without the line before it.

## 5. When something breaks (pseudocode)

```
on surprise (red test, crash, wrong value, unexplained wait):
    1. REPRODUCE   = the smallest fast run that shows it
    2. SWITCH ON   = only the groups that concern it; run ONCE; save the log to a file
    3. SEARCH      = by group, id or message; don't read the whole file; find the first line where reality differs from expectation
    4. NOT NAMED?  = add log lines (not fixes) and go to 2
    5. FIX         = change the code at the origin the log named
    6. TIDY        = keep the lines that helped, remove the probes that didn't
```

- No change of behaviour until a log line names the origin. Reports, retries and briefs cite the saved file and the deciding line.
- Never make it green by moving code around (reordering, retries, sleeps, longer timeouts) without a log line that shows why.
- A test on real sockets, processes or threads can't be replayed: its saved log is the only replay. Its error names the stage that timed out.

## 6. Tools

| Stack | Group | Context | Switch on |
|-------|-------|---------|-----------|
| Rust (tracing, `bevy::log`) | `target: <GROUP>` on the line, a `const` `&str`; without it, the module path is the group | a span | `RUST_LOG=<group>=trace,<other>=debug`; tests also need `--no-capture` |
| Python (loguru) | `logger.bind(group=…)`, filtered where the sink is added | `logger.contextualize(…)` | `LOGURU_LEVEL=TRACE`, `pytest -s` |
| Other | the project's leveled logger | | its `AGENTS.md` |

Rust: a line with its own `target` is **not** matched by its crate's name, so `RUST_LOG=<crate>=trace` hides it without a warning. An empty log → check the
targets first. A span has a target and a level too: filtered out, its id is missing from the lines.

## 7. Smells

* Code that waits or calls an outside program without a line, or a timeout that doesn't say what it waited for.
* Caller and callee log the same event.
* "Entering", "leaving", "here": a line with no value.
* A loop that prints the same line every time.
* A line that can't be linked to its request, player or connection.
* A group so broad that switching it on floods the file, or one named after a file.
* Everything at info: the signal drowns.
* A comment that explains what happens at run time.
* Fixing from a guess, or running the same failing test again without a new log line in between.
