//! Tracks an edit until the bridge confirms the requested text.
#[derive(Debug)]
pub(crate) struct Edition {
    pub conv: String,
    pub id: String,
    pub attente: Option<String>,
    pub confirme: bool,
}

impl Edition {
    pub fn new(conv: String, id: String) -> Self {
        Self { conv, id, attente: None, confirme: false }
    }

    pub fn recevoir(&mut self, conv: &str, id: &str, texte: &str, edited: bool) {
        if conv == self.conv && id == self.id && edited
            && self.attente.as_deref() == Some(texte.trim())
        {
            self.confirme = true;
        }
    }

    pub fn rejeter(&mut self, conv: &str, id: &str) {
        if (conv.is_empty() || conv == self.conv) && (id.is_empty() || id == self.id) {
            self.attente = None;
            self.confirme = false;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_the_requested_edit_confirms() {
        let mut edit = Edition::new("chat".into(), "message".into());
        edit.attente = Some("corrected\ntext".into());
        for (conv, id, text, edited) in [
            ("other", "message", "corrected\ntext", true),
            ("chat", "other", "corrected\ntext", true),
            ("chat", "message", "old text", true),
            ("chat", "message", "corrected\ntext", false),
        ] {
            edit.recevoir(conv, id, text, edited);
            assert!(!edit.confirme);
        }
        edit.recevoir("chat", "message", "corrected\ntext", true);
        assert!(edit.confirme);
    }

    #[test]
    fn rejection_allows_retry_and_ignores_other_edits() {
        let mut edit = Edition::new("chat".into(), "message".into());
        edit.attente = Some("draft".into());
        edit.rejeter("other", "message");
        assert_eq!(edit.attente.as_deref(), Some("draft"));
        edit.rejeter("chat", "message");
        assert!(edit.attente.is_none());
        assert!(!edit.confirme);
        edit.attente = Some("retry".into());
        edit.recevoir("chat", "message", "retry", true);
        assert!(edit.confirme);
    }
}
