use std::io::Write;
use std::process::{Command, Stdio};
use std::thread;

use amane::Service;

use super::results::{Entry, Kind};
use super::Overlay;

const CLIPHIST: &str = "@cliphist@";
const WL_COPY: &str = "@wlcopy@";

#[derive(Default)]
struct History {
    entries: Vec<Item>,
    generation: u64,
    loading: bool,
    copying: bool,
    confirming_clear: bool,
    clearing: bool,
    error: Option<&'static str>,
}

struct Item {
    id: String,
    preview: String,
}

impl History {
    fn can_clear(&self) -> bool {
        !self.loading && !self.copying && !self.clearing && self.error.is_none()
            && !self.entries.is_empty()
    }

    fn request_clear(&mut self) -> bool {
        self.confirming_clear = self.can_clear();
        self.confirming_clear
    }

    fn begin_clear(&mut self) -> Option<u64> {
        if !self.confirming_clear || !self.can_clear() {
            return None;
        }
        self.confirming_clear = false;
        self.clearing = true;
        self.generation = self.generation.wrapping_add(1);
        Some(self.generation)
    }

    fn finish_clear(&mut self, generation: u64, result: Result<(), &'static str>) {
        if self.generation != generation {
            return;
        }
        self.clearing = false;
        self.error = result.err();
        if result.is_ok() {
            self.entries.clear();
        }
    }
}

impl Service for History {
    fn new() -> Self {
        Self::default()
    }
}

pub fn refresh() {
    let generation = {
        let mut history = History::write();
        // Reopening during deletion must not load entries that are being removed.
        if history.clearing {
            return;
        }
        history.generation = history.generation.wrapping_add(1);
        history.entries.clear();
        history.error = None;
        history.loading = true;
        history.copying = false;
        history.confirming_clear = false;
        history.generation
    };
    thread::spawn(move || {
        let result = list(Command::new(CLIPHIST));
        let mut history = History::write();
        if history.generation != generation {
            return;
        }
        history.loading = false;
        match result {
            Ok(entries) => history.entries = entries,
            Err(error) => history.error = Some(error),
        }
    });
}

pub fn find(query: &str) -> Vec<Entry> {
    let history = History::read();
    if history.confirming_clear {
        return vec![
            Entry {
                name: String::from("Cancel"),
                description: Some(String::from("Keep all saved clipboard entries")),
                glyph: Some("\u{f0156}"),
                kind: Kind::ClipboardCancel,
            },
            Entry {
                name: String::from("Delete all clipboard history"),
                description: Some(String::from("Permanently remove every saved entry")),
                glyph: Some("\u{f01b4}"),
                kind: Kind::ClipboardConfirm,
            },
        ];
    }
    if history.loading || history.copying || history.clearing || history.error.is_some() {
        return Vec::new();
    }
    let search = query.trim().to_lowercase();
    let mut entries: Vec<_> = history.entries.iter()
        .filter(|item| item.preview.to_lowercase().contains(&search))
        .map(|item| {
            let binary = item.preview.starts_with("[[ binary data");
            Entry {
                name: item.preview.clone(),
                description: Some(String::from(if binary {
                    "Image or file · Enter to copy"
                } else {
                    "Text · Enter to copy"
                })),
                glyph: Some(if binary { "\u{f021f}" } else { "\u{f014d}" }),
                kind: Kind::Clipboard(item.id.clone()),
            }
        })
        .collect();
    if history.can_clear() && (search.is_empty() || "delete all clipboard history clear".contains(&search)) {
        entries.push(Entry {
            name: String::from("Delete all clipboard history…"),
            description: Some(String::from("Review before deleting; current clipboard is kept")),
            glyph: Some("\u{f01b4}"),
            kind: Kind::ClipboardClear,
        });
    }
    entries
}

pub fn confirming_clear() -> bool {
    History::read().confirming_clear
}

pub fn request_clear() -> bool {
    History::write().request_clear()
}

pub fn cancel_clear() {
    History::write().confirming_clear = false;
}

pub fn clear() {
    let Some(generation) = History::write().begin_clear() else {
        return;
    };
    thread::spawn(move || {
        let result = wipe(Command::new(CLIPHIST));
        History::write().finish_clear(generation, result);
    });
}

pub fn empty_text() -> &'static str {
    let history = History::read();
    if history.loading {
        "Loading clipboard history…"
    } else if history.copying {
        "Restoring clipboard…"
    } else if history.clearing {
        "Deleting clipboard history…"
    } else if let Some(error) = history.error {
        error
    } else if history.entries.is_empty() {
        "Your clipboard history is empty"
    } else {
        "No matching clipboard entries"
    }
}

pub fn copy(id: String) {
    let generation = {
        let mut history = History::write();
        if history.loading || history.copying || history.clearing || history.confirming_clear {
            return;
        }
        history.copying = true;
        history.error = None;
        history.generation
    };
    thread::spawn(move || {
        let result = decode(Command::new(CLIPHIST), &id).and_then(|bytes| {
            // Keep raw bytes intact; wl-copy infers the MIME type for images.
            input(Command::new(WL_COPY), &bytes, false).map(|_| ())
                .map_err(|_| "Could not restore the clipboard. Reopen to retry.")
        });
        {
            let mut history = History::write();
            if history.generation != generation {
                return;
            }
            history.copying = false;
            history.error = result.err();
        }
        if result.is_ok() {
            // A completed worker must not close a newly opened app launcher.
            let mut overlay = Overlay::write();
            if overlay.clipboard_mode && History::read().generation == generation {
                overlay.launcher.hide();
            }
        }
    });
}

pub fn copy_text(text: String) {
    thread::spawn(move || {
        let mut command = Command::new(WL_COPY);
        command.args(["--type", "text/plain;charset=utf-8"]);
        if input(command, text.as_bytes(), false).is_err() {
            eprintln!("Could not copy calculator result to the clipboard");
        }
    });
}

fn list(mut command: Command) -> Result<Vec<Item>, &'static str> {
    let output = command.arg("list").output()
        .map_err(|_| "Could not load clipboard history. Reopen to retry.")?;
    if !output.status.success() {
        // cliphist has no database until the first clipboard entry is stored.
        if String::from_utf8_lossy(&output.stderr).contains("please store something first") {
            return Ok(Vec::new());
        }
        return Err("Could not load clipboard history. Reopen to retry.");
    }
    Ok(String::from_utf8_lossy(&output.stdout).lines().filter_map(|line| {
        let (id, preview) = line.split_once('\t')?;
        if id.is_empty() || !id.bytes().all(|byte| byte.is_ascii_digit()) {
            return None;
        }
        Some(Item { id: id.to_owned(), preview: preview.to_owned() })
    }).collect())
}

fn decode(mut command: Command, id: &str) -> Result<Vec<u8>, &'static str> {
    command.arg("decode");
    // An ID alone must not have a trailing newline (cliphist parses it as-is).
    input(command, id.as_bytes(), true)
        .map_err(|_| "That entry is no longer available. Reopen the clipboard picker.")
}

fn wipe(mut command: Command) -> Result<(), &'static str> {
    command.arg("wipe").stdout(Stdio::null()).stderr(Stdio::null())
        .status().ok().filter(|status| status.success()).map(|_| ())
        .ok_or("Could not delete clipboard history. Reopen to retry.")
}

fn input(mut command: Command, bytes: &[u8], capture: bool) -> Result<Vec<u8>, ()> {
    let mut child = command.stdin(Stdio::piped())
        .stdout(if capture { Stdio::piped() } else { Stdio::null() })
        .stderr(Stdio::null()).spawn().map_err(|_| ())?;
    let written = child.stdin.take().ok_or(())?.write_all(bytes);
    let output = child.wait_with_output().map_err(|_| ())?;
    if written.is_ok() && output.status.success() {
        Ok(output.stdout)
    } else {
        Err(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::PathBuf;
    use std::sync::atomic::{AtomicUsize, Ordering};

    static NEXT: AtomicUsize = AtomicUsize::new(0);
    struct Database(PathBuf);
    impl Database {
        fn new() -> Self {
            let path = std::env::temp_dir().join(format!("amane-clipboard-{}-{}",
                std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
            std::fs::create_dir(&path).unwrap();
            Self(path)
        }
        fn command(&self) -> Command {
            let mut command = Command::new(CLIPHIST);
            command.arg("-db-path").arg(self.0.join("db"));
            command
        }
        fn store(&self, bytes: &[u8]) {
            let mut command = self.command();
            command.arg("store");
            input(command, bytes, false).unwrap();
        }
    }
    impl Drop for Database {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn empty_history_and_missing_entry_are_handled() {
        let db = Database::new();
        assert!(list(db.command()).unwrap().is_empty());
        assert!(decode(db.command(), "999999").is_err());
    }

    #[test]
    fn duplicate_previews_keep_distinct_ids_and_exact_content() {
        let db = Database::new();
        let first = format!("{}first", "a".repeat(200));
        let second = format!("{}second", "a".repeat(200));
        db.store(first.as_bytes());
        db.store(second.as_bytes());
        let entries = list(db.command()).unwrap();
        assert_eq!(entries.len(), 2);
        assert_eq!(entries[0].preview, entries[1].preview);
        assert_ne!(entries[0].id, entries[1].id);
        assert_eq!(decode(db.command(), &entries[0].id).unwrap(), second.as_bytes());
        assert_eq!(decode(db.command(), &entries[1].id).unwrap(), first.as_bytes());
    }

    #[test]
    fn unicode_whitespace_and_binary_data_round_trip() {
        let db = Database::new();
        for bytes in ["  Příliš žluťoučký\t🦋\n\n".as_bytes(), b"\x89PNG\r\n\x1a\n\0\xff\x80binary"] {
            db.store(bytes);
            let entries = list(db.command()).unwrap();
            assert_eq!(decode(db.command(), &entries[0].id).unwrap(), bytes);
        }
    }

    fn history() -> History {
        History {
            entries: vec![Item { id: String::from("1"), preview: String::from("Saved text") }],
            ..History::default()
        }
    }

    #[test]
    fn deletion_requires_confirmation_and_cancel_preserves_entries() {
        let mut history = history();
        assert!(history.begin_clear().is_none());
        assert!(history.request_clear());
        history.confirming_clear = false;
        assert!(history.begin_clear().is_none());
        assert_eq!(history.entries.len(), 1);
        assert!(!History::default().request_clear());
    }

    #[test]
    fn deletion_is_single_flight_and_failure_preserves_entries() {
        for result in [Ok(()), Err("Permission denied")] {
            let mut history = history();
            assert!(history.request_clear());
            let generation = history.begin_clear().unwrap();
            assert!(!history.request_clear());
            assert!(history.begin_clear().is_none());
            history.finish_clear(generation, result);
            assert!(!history.clearing);
            assert_eq!(history.entries.is_empty(), result.is_ok());
            assert_eq!(history.error, result.err());
        }
    }

    #[test]
    fn stale_deletion_completion_does_not_replace_newer_history() {
        let mut history = history();
        history.generation = 2;
        history.finish_clear(1, Ok(()));
        assert_eq!(history.entries.len(), 1);
    }

    #[test]
    fn launcher_defaults_to_cancel_and_escape_keeps_history() {
        use super::super::{key_pressed, launch_selected};
        *History::write() = history();
        {
            let mut overlay = Overlay::write();
            overlay.clipboard_mode = true;
            overlay.launcher.shown = true;
            overlay.query = String::from("clear");
            overlay.selected = 0;
        }
        launch_selected();
        assert!(confirming_clear());
        assert!(matches!(find("")[0].kind, Kind::ClipboardCancel));
        assert_eq!(Overlay::read().selected, 0);
        key_pressed(amane::Key::Enter);
        assert!(!confirming_clear());
        assert_eq!(History::read().entries.len(), 1);

        assert!(request_clear());
        key_pressed(amane::Key::Escape);
        assert!(!confirming_clear());
        assert!(Overlay::read().launcher.shown);
        assert_eq!(History::read().entries.len(), 1);
        *History::write() = History::default();
        Overlay::write().launcher.hide();
    }

    #[test]
    fn deletion_only_removes_the_isolated_test_database() {
        let db = Database::new();
        db.store("Saved text 🦋".as_bytes());
        assert_eq!(list(db.command()).unwrap().len(), 1);
        wipe(db.command()).unwrap();
        assert!(list(db.command()).unwrap().is_empty());
    }
}
