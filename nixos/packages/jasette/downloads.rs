use std::collections::{HashMap, HashSet};
use std::fs;
use std::io;
use std::path::{Path, PathBuf};

#[derive(Default)]
pub(crate) struct Downloads {
    // None while choosing a path or copying; Some while awaiting the original.
    pub pending: HashMap<String, Option<PathBuf>>,
    pub saved: HashSet<String>,
    pub ready: Vec<(String, PathBuf, PathBuf)>,
}

impl Downloads {
    // Returns true only when an original requested for saving failed.
    pub fn received(&mut self, id: &str, path: Option<&Path>, full: bool) -> bool {
        if !full {
            return false;
        }
        if let Some(path) = path {
            if let Some(target) = self.take_destination(id) {
                self.ready
                    .push((id.to_string(), path.to_path_buf(), target));
            }
            false
        } else {
            self.fail(id)
        }
    }

    pub fn take_destination(&mut self, id: &str) -> Option<PathBuf> {
        self.pending.get_mut(id).and_then(Option::take)
    }

    pub fn fail(&mut self, id: &str) -> bool {
        if self.pending.get(id).is_some_and(Option::is_some) {
            self.pending.remove(id);
            true
        } else {
            false
        }
    }
}

pub fn filename(name: &str, mime: &str) -> String {
    let clean: String = name
        .rsplit(['/', '\\'])
        .next()
        .unwrap_or_default()
        .chars()
        .filter(|c| !c.is_control())
        .collect();
    let clean = clean.trim();
    let extension = match mime {
        "image/jpeg" => "jpg",
        "image/png" => "png",
        "image/gif" => "gif",
        "image/webp" => "webp",
        "image/avif" => "avif",
        "image/heic" => "heic",
        "image/heif" => "heif",
        "image/bmp" => "bmp",
        "image/tiff" => "tiff",
        "video/mp4" => "mp4",
        "video/webm" => "webm",
        "video/quicktime" => "mov",
        "video/x-matroska" => "mkv",
        "video/x-msvideo" => "avi",
        "video/mpeg" => "mpeg",
        "video/3gpp" => "3gp",
        _ => "bin",
    };
    if clean.is_empty() || matches!(clean, "." | "..") {
        format!(
            "{}.{extension}",
            if mime.starts_with("video/") {
                "video"
            } else {
                "image"
            }
        )
    } else if Path::new(clean).extension().is_none() {
        format!("{clean}.{extension}")
    } else {
        clean.to_string()
    }
}

pub fn original_path(
    original: Option<&PathBuf>,
    cached: Option<&PathBuf>,
    thumbnail_only: bool,
) -> Option<PathBuf> {
    original
        .filter(|p| p.is_file())
        .or_else(|| {
            if thumbnail_only {
                None
            } else {
                cached.filter(|p| p.is_file())
            }
        })
        .cloned()
}

pub fn save(source: &Path, destination: &Path) -> io::Result<()> {
    let source_meta = fs::metadata(source)?;
    if let Ok(target_meta) = fs::metadata(destination) {
        #[cfg(unix)]
        {
            use std::os::unix::fs::MetadataExt;
            if source_meta.dev() == target_meta.dev() && source_meta.ino() == target_meta.ino() {
                return Ok(());
            }
        }
        let _ = (source_meta, target_meta);
        if fs::canonicalize(source)? == fs::canonicalize(destination)? {
            return Ok(());
        }
    }
    fs::copy(source, destination)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fixture() -> PathBuf {
        let path = std::env::temp_dir().join(format!(
            "jasette-download-{}-{}",
            std::process::id(),
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap()
                .as_nanos()
        ));
        fs::create_dir(&path).unwrap();
        path
    }

    #[test]
    fn suggested_names_preserve_extensions_and_strip_paths() {
        assert_eq!(filename("../../photo.png", "image/png"), "photo.png");
        assert_eq!(
            filename("C:\\folder\\clip.mov", "video/quicktime"),
            "clip.mov"
        );
        assert_eq!(filename("holiday", "image/jpeg"), "holiday.jpg");
        assert_eq!(filename("\0\n", "video/mp4"), "video.mp4");
        assert_eq!(filename("..", "image/webp"), "image.webp");
    }

    #[test]
    fn previews_are_never_saved_as_originals_and_stale_paths_are_ignored() {
        let root = fixture();
        let preview = root.join("preview.jpg");
        let original = root.join("original.jpg");
        fs::write(&preview, b"preview").unwrap();
        assert_eq!(original_path(None, Some(&preview), true), None);
        assert_eq!(original_path(Some(&original), Some(&preview), true), None);
        assert_eq!(
            original_path(None, Some(&preview), false),
            Some(preview.clone())
        );
        fs::write(&original, b"original").unwrap();
        assert_eq!(
            original_path(Some(&original), Some(&preview), true),
            Some(original)
        );
        fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn full_file_is_copied_and_aliases_do_not_truncate_the_source() {
        let root = fixture();
        let source = root.join("original.mp4");
        let destination = root.join("saved.mp4");
        let data = b"\x00\x00\x00\x18ftypmp42\x00\xfforiginal video";
        fs::write(&source, data).unwrap();
        save(&source, &destination).unwrap();
        assert_eq!(fs::read(&destination).unwrap(), data);
        save(&source, &source).unwrap();
        let alias = root.join("alias.mp4");
        fs::hard_link(&source, &alias).unwrap();
        save(&source, &alias).unwrap();
        assert_eq!(fs::read(&source).unwrap(), data);
        assert!(save(&root.join("missing"), &destination).is_err());
        assert_eq!(fs::read(&destination).unwrap(), data);
        fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn original_is_consumed_once_and_unrelated_failures_do_not_cancel_the_dialog() {
        let mut state = Downloads::default();
        state.pending.insert("media".into(), None);
        assert!(!state.fail("media"));
        assert!(state.pending.contains_key("media"));
        state
            .pending
            .insert("media".into(), Some(PathBuf::from("saved.jpg")));
        assert_eq!(
            state.take_destination("media"),
            Some(PathBuf::from("saved.jpg"))
        );
        assert_eq!(state.take_destination("media"), None);
        state
            .pending
            .insert("media".into(), Some(PathBuf::from("retry.jpg")));
        assert!(state.fail("media"));
        assert!(!state.pending.contains_key("media"));
    }

    #[test]
    fn preview_events_do_not_finish_a_save_and_originals_are_copied_once() {
        let mut state = Downloads::default();
        state
            .pending
            .insert("media".into(), Some(PathBuf::from("saved.jpg")));
        assert!(!state.received("media", Some(Path::new("preview.webp")), false));
        assert!(state.ready.is_empty());
        assert_eq!(state.pending["media"], Some(PathBuf::from("saved.jpg")));
        assert!(!state.received("media", Some(Path::new("original.jpg")), true));
        assert_eq!(
            state.ready,
            vec![("media".into(), "original.jpg".into(), "saved.jpg".into())]
        );
        assert!(!state.received("media", Some(Path::new("original.jpg")), true));
        assert_eq!(state.ready.len(), 1);
        state
            .pending
            .insert("retry".into(), Some(PathBuf::from("retry.jpg")));
        assert!(state.received("retry", None, true));
        assert!(!state.pending.contains_key("retry"));
    }
}
