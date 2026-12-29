# Profiling a Rust project

For who runs step 4 on a Rust repo. Use the repo's own recipes where they exist. Flags with `-Z` need a nightly toolchain; add them in a throwaway copy with its own `CARGO_TARGET_DIR`.

## The build is slow

| Question | Command |
|---|---|
| Which package, and what waits for what? | `cargo build --timings` (with the repo's usual flags) |
| Which compiler phase takes the time and the memory? | `cargo rustc -p {{crate}} --lib --profile test -- -Ztime-passes` |
| Which generic functions produce the most machine code? | the same with `-Zdump-mono-stats=<dir> -Zdump-mono-stats-format=json` |

- `-Ztime-passes` prints time and memory per phase. It says which fixes can't help: a faster linker is useless when linking is a small part.
- Most time in code generation: look at how much code is generated (generics, macros, dependencies' generics) before trying settings.
- Without `--profile test` you measure the package without its tests.

## The tests are slow

1. **Per test**: `cargo nextest run` prints times, and its JUnit file keeps them if the repo sets one up. Sum them per module: one slow group or a few slow tests?
2. **Per function**, with `perf`. Build the tests with frame pointers in a second throwaway build folder: `RUSTFLAGS="-Cforce-frame-pointers=yes"`. Without them the callers are often missing.
   - A few slow tests first; get the binary with `cargo nextest list --message-format json` (`binary-path`):
     `perf record -N --call-graph fp --user-callchains -F 499 -o <file> <binary> --exact <test>`, then `perf report -i <file> --stdio --no-inline --children -g none`.
   - Then the whole run, to see what counts overall: the same `perf record` with a low `-F` in front of `cargo nextest run ...`.
   - `-N` keeps perf from copying your binaries to `~/.debug`. Without `--user-callchains` a normal user gets "Failure to open event", because perf also asks for the system's own calls.
   - Counting samples yourself (`perf script`)? Weigh each by its `period`: at process start perf takes many tiny samples, and equal weights overstate the start.
   - Still not permitted, and `cat /proc/sys/kernel/perf_event_paranoid` is above 2 → ask the user to allow it once, for good:
     `echo 'kernel.perf_event_paranoid=2' | sudo tee /etc/sysctl.d/99-perf.conf && sudo sysctl -p /etc/sysctl.d/99-perf.conf`. Don't write a replacement profiler.
3. **Read it**: a function on the stack in most samples of several tests is the shared cause. Ask who calls it so often before making it faster.

For a benchmark of one small function, pass inputs and results through `std::hint::black_box`, or the compiler may remove the work.
