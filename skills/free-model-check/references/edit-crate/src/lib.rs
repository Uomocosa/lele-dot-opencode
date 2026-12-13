pub fn parse_port(s: &str) -> u16 {
    s.trim().parse().unwrap()
}

#[cfg(test)]
mod tests {
    use super::parse_port;

    #[test]
    fn parses_trimmed_port() {
        assert_eq!(parse_port(" 8080 "), 8080);
    }
}
