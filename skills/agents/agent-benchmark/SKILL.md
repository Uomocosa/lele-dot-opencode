---
name: agent-benchmark
description: "Use only when the user invokes /agent-benchmark <project>. Makes that project's development cycle (build, tests, hooks, push) faster and lighter on the PC with the same safety - measures, profiles, fixes one thing at a time, keeps only proven gains, reports before/after. Works with any project."
disable-model-invocation: true
---

# Agent benchmark

The user types only `/agent-benchmark <project>`. Afterwards the project's development cycle is faster or needs less of the PC, and every check is as strong as before.
You work alone, without workers. Load `definition-work-terms`, `opencode-git-workflow` and the repo's own skills for testing and landing.

**Resources count as much as seconds.** Memory, CPU time and disk decide how many agents can work side by side. A fix that saves seconds
and costs more of what runs out first is no gain.

## What you may do

| Without asking | Only after the user's yes, with numbers and the diff |
|---|---|
| measure and profile; experiments in throwaway copies | build settings, toolchain, hooks, recipes, scripts, flags |
| small behaviour-preserving fixes, one commit each | deleting, merging, ignoring or moving tests; splitting a package |
| | larger refactors: propose them, for Rust with `refactor-workflow-rs` |

- Never weaken a check, raise a timeout, or skip a hook to get a better number.
- Respect the repo's rule on where tests live; don't propose moving them to gain time.
- Don't propose again what the user rejected (step 1).

## Workflow

1. **Read what is known.** The repo's `docs/benchmark.md`: checks and their commands, the main package, what was tried or rejected, one result line per run. Missing → write it in this run.
   Then the experiments log, `<workspace>/.local-run/orchestrator/experiments/README.md` (workspace = the folder that holds the repos). An answer that isn't outdated is not measured again.
2. **Is the PC free?** No other agent, build, backup, game or heavy program; enough free memory and disk; repo clean and pushed. If not, say what is in the way and stop; close nothing yourself.
   Check again before each long run. The user starts a game or asks for the PC → stop your runs at once.
3. **Baseline.** Measure what the project does often: the check while editing, one filtered test, the test build, the full suite, the commit and push hooks.
   Do it after a real edit, in the main package and in one it depends on; a run with nothing to build says little. For each: wall time, CPU time, disk written, exit code, and peak memory twice:
   of all its processes together (for the report: it decides how much fits side by side) and of the largest single one (for the log: it finds the culprit).
4. **Find the cause with a profiler, before any idea for a fix.** Split each number first: waiting, compiling, linking, running tests, hooks. Then profile only the largest part, from the overview to the detail:
   which step → which package or test → which function. Look for one cause shared by many slow tests before tuning a single test. Rust: `references/rust.md`.
   No single cause is a result too: write it down and go on.
5. **Rank** by (saving in time and resources) × (how often it runs in a milestone). A check that runs dozens of times beats the push that runs once.
   Usual places: checks done twice, setup repeated in every test, tests that play through a lot to reach one situation, a hot function, a package rebuilt without need, hook steps that could run side by side.
6. **Fix one thing, measure again** (rules below). No clear gain → undo it. A gain → the same tests exist and pass, then commit.
7. **Similar tests**, a limited part per run, slowest first. Break the mechanism they test in a few realistic ways, one at a time, and note which tests turn red. A test is a candidate only if others catch
   every break it catches and it shows no rule of its own. Prefer merging two tests to deleting one. Never delete a test for a known bug. Never commit a break.
8. **Finish**: the full suite is green, push the safe fixes the way the repo lands work, delete your throwaway folders, update `docs/benchmark.md` and the experiments log.
9. **Report**, then stop. One table before → after for time, CPU, memory and disk, against this run's baseline and the last run; what was fixed; what gave nothing.
   Then one list for one yes: settings (with diff), tests to delete or merge (each with the breaks tried and the tests that catch them), larger work.
   Too large for one agent → propose a plan with `delta-plan`.

Stop when the best fix left saves less than equal runs differ among themselves, or when the ranked list is done.

## Measuring so the number is true

- **Same case before and after**: same edit, same commit, same load. Repeat until you know how much equal runs differ; a smaller gain is no gain. Alternate old and new, so that a busier PC hits both.
- **Discard the first run after changing a setting**: it rebuilds things once and says nothing about daily use.
- **Check the exit code and that something was really built.** A build that failed halfway, or had nothing to do, looks fast.
- **Look at both sides**: a setting can speed up the build and slow down the tests. Count both, by how often each runs.
- **Throwaway copies** for settings and risky trials, with their own build folder; never the build folders or checkouts others use.
- **Log every experiment**, also the ones without gain: question, exact commands, setup, numbers, verdict, what would make it outdated, mistakes made.

## Example

The full suite is slow. Per-test times show no single slow test, but one group takes most of it. Sampling a few tests of that group puts the same function on the stack in most samples:
it rescans all data on every call. Building that data once per caller is a small fix; the same tests stay green and the suite takes about half the time. Tuning single tests would have missed it.
