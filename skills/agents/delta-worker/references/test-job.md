# Test job

Run the whole fast suite without stopping at the first failure (`just test`), with a time limit far above its own time, since the build queue counts
too. Read ALL failures, sort them by cause, look the intended change up in the plan and the jobs' reports, fix everything, compile. Then one filtered run of
what had failed; when that is green, format, lint, clippy and the whole suite again, until green. A test changes only when the plan or the source says the behaviour
changed: the report lists each one with that sentence. Enter every line the jobs' reports have under `Shared documents:`. Also run the ignored known bugs and re-enable those that pass. The report has each cause, its fix, and the runner's
summary line of the last run.
