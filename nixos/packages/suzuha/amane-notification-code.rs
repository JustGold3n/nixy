use std::io::{self, Write};
use std::process::{Command, Stdio};

// Match authentication language as well as a code. A random number in a chat,
// receipt, URL or tracking notification must not replace the user's clipboard.
pub(super) fn extract(summary: &str, body: &str) -> Option<String> {
    let text = plain_text(&format!("{summary}\n{body}"));
    let words: Vec<&str> = text
        .split_whitespace()
        .filter(|word| !word.contains("://") && !word.starts_with("www."))
        .flat_map(|word| word.split(|c: char| !c.is_alphanumeric() && c != '-'))
        .filter(|word| !word.is_empty())
        .collect();
    let lower: Vec<String> = words.iter().map(|word| word.to_lowercase()).collect();
    let cues = [
        "otp",
        "totp",
        "passcode",
        "verification code",
        "security code",
        "authorization code",
        "authorisation code",
        "authentication code",
        "confirmation code",
        "login code",
        "sign in code",
        "sign-in code",
        "signin code",
        "auth code",
        "one time code",
        "one-time code",
        "one time password",
        "one-time password",
        "two factor code",
        "two-factor code",
        "2fa code",
        "mfa code",
        "your code",
        "ověřovací kód",
        "autorizační kód",
        "přihlašovací kód",
        "bezpečnostní kód",
    ];
    let mut anchors = Vec::new();
    for cue in cues {
        let cue: Vec<&str> = cue.split_whitespace().collect();
        for (start, window) in lower.windows(cue.len()).enumerate() {
            if window.iter().map(String::as_str).eq(cue.iter().copied()) {
                anchors.push(start..start + cue.len());
            }
        }
    }
    // Senders often insert their service name: "Your WhatsApp code" or
    // "Your Apple Account code". Exclude ordinary commercial/reference codes.
    let non_auth = [
        "order", "tracking", "discount", "coupon", "promo", "postal", "zip", "error",
    ];
    for start in 0..lower.len() {
        if lower[start] == "your" {
            for end in start + 1..(start + 5).min(lower.len()) {
                if lower[end] == "code"
                    && !lower[start + 1..end]
                        .iter()
                        .any(|word| non_auth.contains(&word.as_str()))
                {
                    anchors.push(start..end + 1);
                }
            }
        }
    }

    let mut candidates = Vec::new();
    let mut index = 0;
    while index < words.len() {
        let word = words[index];
        // Common SMS formatting: 123 456, 123-456, or 1234 5678.
        let next = words.get(index + 1).copied().unwrap_or("");
        let grouped = matches!(word.len(), 3 | 4)
            && next.len() == word.len()
            && word.bytes().all(|c| c.is_ascii_digit())
            && next.bytes().all(|c| c.is_ascii_digit());
        let code = if grouped {
            format!("{word}{next}")
        } else if word.contains('-') && word.bytes().all(|c| c.is_ascii_digit() || c == b'-') {
            word.replace('-', "")
        } else {
            word.to_owned()
        };
        let end = index + if grouped { 2 } else { 1 };
        if valid_code(&code) && !anchors.iter().any(|a| index < a.end && end > a.start) {
            for anchor in &anchors {
                let gap = if end <= anchor.start {
                    end..anchor.start
                } else if index >= anchor.end {
                    anchor.end..index
                } else {
                    continue;
                };
                // Expiry dates, phone numbers and transaction IDs aren't codes.
                let unrelated = [
                    "expires", "expiry", "expired", "minutes", "seconds", "order", "tracking",
                    "phone", "call", "amount", "usd", "eur",
                ];
                if gap.len() <= 5
                    && !lower[gap.clone()]
                        .iter()
                        .any(|word| unrelated.contains(&word.as_str()))
                {
                    candidates.push((gap.len(), code.clone()));
                }
            }
        }
        index = end;
    }
    candidates.sort();
    let (distance, code) = candidates.first()?;
    // Equally plausible, different codes: leave the clipboard alone.
    if candidates.iter().any(|(d, c)| d == distance && c != code) {
        return None;
    }
    Some(code.clone())
}

fn valid_code(code: &str) -> bool {
    if [
        "PLEASE", "ENTER", "NEVER", "SHARE", "IGNORE", "LOGIN", "SIGNIN", "SECURITY", "VALID",
        "MINUTES", "PASSWORD", "APPROVE", "REQUEST", "EXPIRES", "FAILED", "ERROR",
    ]
    .contains(&code)
    {
        return false;
    }
    let compact = code.replace('-', "");
    if !compact.bytes().all(|c| c.is_ascii_alphanumeric()) {
        return false;
    }
    if compact.bytes().all(|c| c.is_ascii_digit()) {
        return (4..=8).contains(&compact.len());
    }
    (4..=10).contains(&compact.len()) && compact.bytes().any(|c| c.is_ascii_digit())
        || (5..=8).contains(&compact.len()) && compact.bytes().all(|c| c.is_ascii_uppercase())
}

fn plain_text(text: &str) -> String {
    let mut result = String::new();
    let mut tag = false;
    for c in text.chars() {
        match c {
            '<' => {
                tag = true;
                result.push(' ');
            }
            '>' => {
                tag = false;
                result.push(' ');
            }
            _ if !tag => result.push(c),
            _ => {}
        }
    }
    result
        .replace("&nbsp;", " ")
        .replace("&#160;", " ")
        .replace("&amp;", "&")
        .replace("&quot;", "\"")
        .replace("&apos;", "'")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
}

// stdin keeps notification contents out of shell syntax and process arguments.
// Wait for wl-copy to own the selection before accepting another notification.
pub(super) fn copy(code: &str) -> io::Result<()> {
    let mut child = Command::new("@wlcopy@")
        .args(["--type", "text/plain;charset=utf-8"])
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()?;
    let written = child.stdin.take().unwrap().write_all(code.as_bytes());
    let status = child.wait()?;
    written?;
    if status.success() {
        Ok(())
    } else {
        Err(io::Error::other("Could not copy notification code"))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn numeric_alphanumeric_and_grouped_codes() {
        for (summary, body, expected) in [
            (
                "Messages",
                "Your verification code is 012345. Do not share it.",
                "012345",
            ),
            ("Authorization code: 1234", "", "1234"),
            (
                "Authorisation code",
                "Use 76543210 to continue.",
                "76543210",
            ),
            ("OTP", "123456 is your one-time password.", "123456"),
            ("Chat", "aB12cd is your login code.", "aB12cd"),
            ("Steam", "Your sign-in code: ABCDE", "ABCDE"),
            ("Security code", "123 456", "123456"),
            ("Security code", "123-456", "123456"),
            ("Messages", "Your code is 456789", "456789"),
            ("Messages", "Your WhatsApp code: 123-456", "123456"),
            ("Mail", "Your Apple Account Code is: 012345", "012345"),
            (
                "Login",
                "123456 is your Google verification code.",
                "123456",
            ),
            ("Verification code", "PLEASE ENTER 123456", "123456"),
            ("Ověřovací kód", "Váš kód je 123456.", "123456"),
            (
                "Verification code",
                "<b>001234</b> expires in 10 minutes.",
                "001234",
            ),
            (
                "Messages",
                "Your verification code is <b>A1B2C3</b>&nbsp;for login",
                "A1B2C3",
            ),
        ] {
            assert_eq!(
                extract(summary, body).as_deref(),
                Some(expected),
                "{summary}: {body}"
            );
        }
    }

    #[test]
    fn unrelated_numbers_hidden_content_and_expiry_are_ignored() {
        for (summary, body) in [
            ("Order shipped", "Order number 123456"),
            ("Chat", "Call me at 12345678"),
            ("Discount code", "SAVE2026"),
            ("Error code", "5000"),
            ("Your discount code", "SAVE2026"),
            ("Your order code", "123456"),
            ("OTP", "REQUEST FAILED"),
            ("Verification code", "Your code expires in 2026"),
            ("Verification code", "https://example.com/123456"),
            (
                "Verification code",
                "<a href='https://example.com/123456'>Open the app</a>",
            ),
            ("OTP", "1234567890"),
            ("OTP", "abc123456789xyz"),
            ("OTP", "No code available"),
            ("OTP", "123456 OTP 654321"),
            ("Chat", ""),
        ] {
            assert_eq!(extract(summary, body), None, "{summary}: {body}");
        }
    }
}
