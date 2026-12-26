// Bounded, in-process arithmetic: never execute launcher input as shell code.
pub fn calculate(query: &str) -> Option<String> {
    let query = query
        .trim()
        .strip_prefix('=')
        .unwrap_or(query.trim())
        .trim();
    if query.is_empty() || query.len() > 256 || !query.is_ascii() {
        return None;
    }
    // Both separators mean a decimal point; neither is a thousands separator.
    let query = query.replace(',', ".");
    let mut parser = Parser {
        input: query.as_bytes(),
        cursor: 0,
    };
    let value = parser.expression()?;
    parser.whitespace();
    if parser.cursor != parser.input.len() || !value.is_finite() {
        return None;
    }
    // Twelve significant digits hide binary floating-point noise without
    // rounding very small values to zero. Normalize negative zero as well.
    let rounded: f64 = format!("{value:.11e}").parse().ok()?;
    Some(if rounded == 0.0 {
        "0".to_owned()
    } else {
        rounded.to_string()
    })
}

struct Parser<'a> {
    input: &'a [u8],
    cursor: usize,
}

impl Parser<'_> {
    fn whitespace(&mut self) {
        while self
            .input
            .get(self.cursor)
            .is_some_and(u8::is_ascii_whitespace)
        {
            self.cursor += 1;
        }
    }

    fn take(&mut self, token: u8) -> bool {
        self.whitespace();
        if self.input.get(self.cursor) == Some(&token) {
            self.cursor += 1;
            true
        } else {
            false
        }
    }

    fn expression(&mut self) -> Option<f64> {
        let mut value = self.product()?;
        loop {
            if self.take(b'+') {
                value += self.product()?;
            } else if self.take(b'-') {
                value -= self.product()?;
            } else {
                return value.is_finite().then_some(value);
            }
        }
    }

    fn product(&mut self) -> Option<f64> {
        let mut value = self.unary()?;
        loop {
            if self.take(b'*') {
                value *= self.unary()?;
            } else if self.take(b'/') {
                value /= self.unary()?;
            } else if self.take(b'%') {
                value %= self.unary()?;
            } else {
                return value.is_finite().then_some(value);
            }
        }
    }

    fn unary(&mut self) -> Option<f64> {
        if self.take(b'+') {
            self.unary()
        } else if self.take(b'-') {
            Some(-self.unary()?)
        } else {
            self.power()
        }
    }

    fn power(&mut self) -> Option<f64> {
        let value = self.atom()?;
        // Right associative, with powers binding more tightly than unary minus.
        let value = if self.take(b'^') {
            value.powf(self.unary()?)
        } else {
            value
        };
        value.is_finite().then_some(value)
    }

    fn atom(&mut self) -> Option<f64> {
        self.whitespace();
        if self.take(b'(') {
            let value = self.expression()?;
            return self.take(b')').then_some(value);
        }
        if self.input[self.cursor..].starts_with(b"sqrt") {
            self.cursor += 4;
            if !self.take(b'(') {
                return None;
            }
            let value = self.expression()?.sqrt();
            return (self.take(b')') && value.is_finite()).then_some(value);
        }
        let start = self.cursor;
        self.digits();
        if self.input.get(self.cursor) == Some(&b'.') {
            self.cursor += 1;
            self.digits();
        }
        if matches!(self.input.get(self.cursor), Some(b'e' | b'E')) {
            self.cursor += 1;
            if matches!(self.input.get(self.cursor), Some(b'+' | b'-')) {
                self.cursor += 1;
            }
            self.digits();
        }
        let value: f64 = std::str::from_utf8(&self.input[start..self.cursor])
            .ok()?
            .parse()
            .ok()?;
        value.is_finite().then_some(value)
    }

    fn digits(&mut self) {
        while self.input.get(self.cursor).is_some_and(u8::is_ascii_digit) {
            self.cursor += 1;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn arithmetic_precedence_and_parentheses() {
        for (query, expected) in [
            ("12*8", "96"),
            ("2+3*4", "14"),
            ("(20+5)/4", "6.25"),
            ("-2^2", "-4"),
            ("(-2)^2", "4"),
            ("2^3^2", "512"),
            ("2^-3", "0.125"),
            ("10%3", "1"),
            ("2*-3", "-6"),
            ("sqrt(81)+6", "15"),
            (" = .5 + 1.5 ", "2"),
            ("0.1+0.2", "0.3"),
            ("1e3/4", "250"),
            ("-0", "0"),
            ("42", "42"),
            ("1e-20", "0.00000000000000000001"),
        ] {
            assert_eq!(calculate(query).as_deref(), Some(expected), "{query}");
        }
    }

    #[test]
    fn decimal_commas_and_points_are_interchangeable() {
        for (query, expected) in [
            ("1,5+2,5", "4"),
            ("1,5+2.5", "4"),
            (",5*8", "4"),
            ("-0,25*4", "-1"),
            ("(2,5+1)/0,5", "7"),
            ("sqrt(2,25)", "1.5"),
            ("1,5e2", "150"),
            ("= 0,1+0,2", "0.3"),
        ] {
            assert_eq!(calculate(query).as_deref(), Some(expected), "{query}");
            assert_eq!(calculate(query), calculate(&query.replace(',', ".")));
        }
        for query in [",", "1,,2", "1,2,3", "1,2.3", "1.2,3", "1e,2"] {
            assert_eq!(calculate(query), None, "{query}");
        }
    }

    #[test]
    fn incomplete_invalid_and_non_math_queries_produce_no_result() {
        for query in [
            "",
            "=",
            "2+",
            "(2+3",
            "2)",
            ".",
            "1e",
            "1e+",
            "1 2",
            "sqrt(-1)",
            "sqrt(4",
            "1/0",
            "0/0",
            "1%0",
            "1e999",
            "2^9999",
            "firefox",
            "1password",
            "> settings",
            "!work",
            "$(id)",
            "2;id",
            "2\nquit",
            "NaN",
            "inf",
            "２+３",
            "2**3",
            "2(3)",
        ] {
            assert_eq!(calculate(query), None, "{query}");
        }
    }

    #[test]
    fn bounded_input_handles_nesting_and_repeated_operators() {
        assert_eq!(
            calculate(&format!("{}1{}", "(".repeat(100), ")".repeat(100))).as_deref(),
            Some("1")
        );
        assert_eq!(
            calculate(&format!("{}1", "-".repeat(255))).as_deref(),
            Some("-1")
        );
        assert_eq!(calculate(&"1".repeat(257)), None);
        assert_eq!(calculate(&"(".repeat(256)), None);
    }
}
