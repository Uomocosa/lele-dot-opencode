Edit the crate in this folder (and nothing outside it). Run `cargo test 2>&1` when done.

Make `parse_port` in `src/lib.rs` return `Result<u16, ParsePortError>`, where `ParsePortError` is a
`thiserror` enum with exactly these variants: `Empty` ("empty input"), `NotANumber` carrying the
`std::num::ParseIntError` as its `#[source]`, and `Zero` ("port 0 is not allowed").
Update the existing test and add one test per error variant. No `unwrap`/`expect` outside tests.
Do not add dependencies. Finish with a 3-line report: what changed, test result, anything unsure.
