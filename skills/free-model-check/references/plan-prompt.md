Plan only, make NO edits. Answer in your final message.

A Rust function today:

```rust
pub fn parse_port(s: &str) -> u16 {
    s.trim().parse().unwrap()
}
```

Callers: `let port = parse_port(&env_var);` in `src/main.rs` (main returns `()`), and
a test `assert_eq!(parse_port(" 8080 "), 8080);`.

Task: make it fallible with a `thiserror` error type that distinguishes "empty input",
"not a number" and "port 0 is not allowed", propagate it with `?` from main (switch main
to `anyhow::Result<()>` with context), and add tests for each error case.

Give: (1) a short numbered plan, (2) literal BEFORE/AFTER code previews for every file
touched (Cargo.toml, the function + error type, main.rs, tests), (3) one risk you see.
Keep it under 120 lines.
