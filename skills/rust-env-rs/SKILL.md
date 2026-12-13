---
name: rust-env-rs
description: Use for the preferred non-Nix Rust dev environment — rust-toolchain.toml (toolchain), a justfile (tasks), a prek.toml hook config (git hook gate), and .cargo/config.toml (target-dir/jobs). Covers workspace layout (crates/, root Cargo.toml) a workspace lele.toml plus one lele.toml per crate, and one root clippy.toml per repo. Nix/devenv is legacy (see devenv-rs-legacy).
---

# rust-env-rs — Rust Dev Environment (no Nix)

The preferred, reproducible Rust environment: one toolchain file, one task file, one hook config
per repo. No Nix, no container, no `setup.sh` — `rustup` + `cargo` + `just` + `prek` is the whole install.

## 1. Toolchain — `rust-toolchain.toml`

rustup provisions the channel, components and targets automatically the first time you run `cargo`.

```toml
[toolchain]
channel = "nightly"
components = ["rustc", "cargo", "clippy", "rustfmt"]
targets = ["wasm32-unknown-unknown"]   # only freenet/contract repos
```

## 2. Tasks — `justfile`

`just` is the single source of truth for tasks (replaces `devenv tasks`). Install once:
`cargo install just`.

```just
set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

build:  ; cargo build --all-targets --all-features
clippy: ; cargo clippy --all-targets --all-features -- -D warnings
fmt:    ; cargo fmt -- --check
test:   ; cargo nextest run --all-targets --all-features
lint:   ; lele-lint --config lele.toml .
setup:  ; prek install -t pre-commit -t pre-push
check:  ; prek run --all-files
ci: build check
```

- Keep leaves independent (no `just a: b` chains for checks); `ci` is the only aggregate.
- Test runs, tiers and groups: see §2b.
- In a workspace, run the linter once per crate: `lele-lint --config lele.toml crates/<name>`.
- Call fleet tools by their plain name (`lele-lint`, `lele-bevy-lint`, `lele-function-taxonomy`),
  never `cargo run --manifest-path ../…`. Locally the name resolves to a `<fleet>/bin` shim
  (written by `lele-release setup`) that builds the sibling checkout, so tool changes need no
  `just install`; `LELE_USE_INSTALLED=1` forces the installed binary. See lele-release README.

## 2b. Tests — how runs are grouped, and why

Goal: the loop an agent runs dozens of times a day stays seconds-fast and small in RAM, while nothing
is ever skipped for good. Every heavy kind of test gets a name tag, a tier and, if it hogs a resource,
a nextest group. (Learned 2026-12-06 on freenet-libp2p-bevy-plugin: 90 s fast suite -> 27 s; a
one-test filter that linked ~22 workspace binaries swapped a game out of RAM.)

| Run | Builds | Runs | Who / when |
|---|---|---|---|
| `just tp <package> <pattern>` | that package's test targets only | name filter | workers while iterating (default) |
| `just t <pattern>` | every test binary in the workspace | name filter | only when the pattern spans packages |
| `just test` | all | fast suite (no tagged tests) | worker once before each commit |
| `just previews` / `just slow` | all | one tag | by hand, or via test-all |
| `just test-all` = `test previews slow` | all | everything | pre-push hook; orchestrator pushes at milestones |

```just
[doc('Filtered tests of ONE package: builds only its test binaries.')]
tp PACKAGE PATTERN *FLAGS:
    VK_ICD_FILENAMES={{ _lavapipe }} cargo nextest run -p {{ PACKAGE }} --all-targets --all-features -E 'test(/{{ PATTERN }}/)' {{ FLAGS }}
```
Why `tp` first: cargo builds every target the run *could* select before nextest filters names, so
`just t x` on a workspace whose crates all depend on a core crate re-links every test binary after any
core edit (GBs of linker RAM each). `-p` keeps it to one package's binaries. Note the name filter matches
test names, not packages: tests living in `examples/` or `tests/` crates need their own `tp` call.

**Tags are name suffixes** (filters use `(::|$)` because rstest appends `::case_N`):
- `_png_preview`, `_scene_preview`, `_mp4_preview`: rendered previews (CPU renderer, 5-30 s each).
  Group `render`, max 2 at a time, `LP_NUM_THREADS=4`. A plain `_preview` ending is NOT a tag (it
  swallowed unit tests once). `just previews` runs them.
- `_slow`: any test over 30 s in the fast suite. Split it (one rstest case -> its own fn; a 1k/10k
  loop -> two tests) so the cheap part stays fast. `just slow` runs them.

**Resource groups** (nextest `[test-groups]`; membership by filter):
- `render = { max-threads = 2 }` for previews.
- `network = { max-threads = 4 }` for tests that open real sockets / swarm runtimes. Their
  `#[tokio::test(flavor = "multi_thread", worker_threads = 2)]` — never leave `worker_threads` unset
  (default = one thread per core, times nextest's per-core parallelism). Prefer a deterministic sim
  over real TCP when the crate has one.

```toml
[profile.default]
slow-timeout = "60s"
default-filter = "not test(/_(png|scene|mp4)_preview(::|$)/) and not test(/_slow(::|$)/)"
[test-groups]
render = { max-threads = 2 }
network = { max-threads = 4 }
[[profile.default.overrides]]
filter = "test(/_(png|scene|mp4)_preview(::|$)/)"
test-group = "render"
[profile.default.junit]
path = "junit.xml"
```
`just previews` / `just slow` pass `--ignore-default-filter -E '<tag filter>'`.

**Timings:** junit writes `<workspace>/target/nextest/default/junit.xml` on every run (also hook runs,
whose output prek hides); last run only. Read it for slow (>60 s, or >25% of the suite) and flaky tests.

**Machine share:** agents build at low priority (`nice -n 19 ionice -c3`, and opencode workers in a
capped user scope, see opencode-orchestrator); `.cargo/config.toml` keeps `jobs = 1`.

## 3. Hooks — `prek.toml` driving `just`

`prek` is the hook runner; the `justfile` holds the tasks. One `prek.toml` per repo root
with a `repo: local` hook per check task (`language = "system"`, `entry = "just <recipe>"`,
`pass_filenames = false`, `always_run = true`). Pre-commit runs the fast checks
(`fmt`, `clippy`, `lint`); pre-push runs the slow `test`.

```toml
[[repos]]
repo = "local"

[[repos.hooks]]
id = "clippy"
name = "just clippy"
language = "system"
entry = "just clippy"
pass_filenames = false
always_run = true
priority = "checks"
stages = ["pre-commit"]
```

Install once per clone with `just setup` (`prek install -t pre-commit -t pre-push`); run the
whole gate on demand with `just check` (`prek run --all-files`). Do NOT set
`core.hooksPath` — `prek install` writes shims into `.git/hooks/` and a stray `core.hooksPath`
silently disables them.

## 4. Cargo config — `.cargo/config.toml`

```toml
[build]
target-dir = "/tmp/frt-build"   # space-in-path workaround (tikv-jemalloc-sys rejects spaces)
jobs = 6                        # bound peak RAM on heavy bevy/freenet cold builds
```

`CARGO_TARGET_DIR` in the `[env]` table does **not** redirect cargo's own target dir — use
`[build] target-dir`.

## 5. Workspace layout

```
<repo>/
  Cargo.toml           # [workspace] members = ["crates/..."], [profile.*], [workspace.dependencies]
  rust-toolchain.toml  clippy.toml  lele.toml  justfile  prek.toml
  crates/<name>/       # one crate per dir
```

`[profile.*]` is allowed only at the workspace root — members must drop it. Share versions via
`[workspace.dependencies]` and use `dep.workspace = true` in members.

## 6. One root config per repo

- A workspace `lele.toml` at the root plus one `lele.toml` per member crate; run
  `lele-lint --config lele.toml <crate>` (the crate's own file is resolved through the
  workspace). Paths in a crate file are **crate-relative**. See lele-syntax-rs §2.
- `clippy.toml` (the four `allow-*-in-tests = true`) at the root; the linter finds it by walking up.

## 7. System libraries — README, not a script

Binaries that need OS packages document them in the repo `README` (no `setup.sh`, no container):

- Linux (bevy/freenet): `libasound2-dev libudev-dev libwayland-dev libxkbcommon-dev libx11-dev mesa-vulkan-drivers ffmpeg`
- macOS: `brew install ffmpeg`; Windows: `winget install Gyan.FFmpeg`
- Pure-Rust crates need none.

## Legacy

Crates that still carry `devenv.nix`/`devenv.yaml` use the opt-in `devenv-rs-legacy` skill. Do not
add `devenv.nix` to new repos.
