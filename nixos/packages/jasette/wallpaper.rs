use std::collections::HashMap;
use std::path::PathBuf;
use std::time::{Duration, Instant};

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Colors {
    pub background: u32,
    pub surface: u32,
    pub text: u32,
    pub secondary: u32,
    pub accent: u32,
    pub bubble: u32,
    pub selected: u32,
    pub border: u32,
    pub danger: u32,
}

pub fn mix(a: u32, b: u32, amount: f32) -> u32 {
    [16, 8, 0].into_iter().fold(0, |color, shift| {
        let a = ((a >> shift) & 255) as f32;
        let b = ((b >> shift) & 255) as f32;
        color | (((a + (b - a) * amount).round() as u32) << shift)
    })
}

fn luminance(color: u32) -> f32 {
    let channel = |shift: u32| {
        let value = ((color >> shift) & 255) as f32 / 255.;
        if value <= 0.04045 { value / 12.92 } else { ((value + 0.055) / 1.055).powf(2.4) }
    };
    0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
}

fn contrast(a: u32, b: u32) -> f32 {
    let (a, b) = (luminance(a), luminance(b));
    (a.max(b) + 0.05) / (a.min(b) + 0.05)
}

fn readable(mut color: u32, background: u32, toward: u32, minimum: f32) -> u32 {
    while contrast(color, background) < minimum {
        color = mix(color, toward, 0.06);
    }
    color
}

fn darken(mut color: u32, maximum: f32) -> u32 {
    while luminance(color) > maximum {
        color = mix(color, 0, 0.08);
    }
    color
}

impl Colors {
    // Suzuha writes these simple, quoted hex assignments to Strata's palette.
    pub fn parse(contents: &str) -> Option<Self> {
        let mut values = HashMap::new();
        for line in contents.lines() {
            let Some((key, value)) = line.split_once('=') else { continue };
            let Some(value) = value.trim().strip_prefix("\"#").and_then(|v| v.strip_suffix('"')) else { continue };
            if value.len() != 6 || !value.bytes().all(|c| c.is_ascii_hexdigit()) {
                return None;
            }
            if values.insert(key.trim(), u32::from_str_radix(value, 16).ok()?).is_some() {
                return None;
            }
        }
        let background = darken(*values.get("background")?, 0.012);
        let surface = darken(*values.get("surface")?, 0.025);
        let selected = mix(surface, *values.get("accent")?, 0.16);
        let lightest = if luminance(selected) > luminance(surface) { selected } else { surface };
        let text = readable(*values.get("text")?, lightest, 0xffffff, 7.);
        let accent = readable(*values.get("accent")?, lightest, 0xffffff, 4.5);
        Some(Self {
            background,
            surface,
            text,
            secondary: readable(mix(background, *values.get("dim_text")?, 0.85), lightest, 0xffffff, 4.5),
            accent,
            bubble: readable(*values.get("accent")?, 0xffffff, 0, 4.5),
            selected,
            border: mix(surface, accent, 0.24),
            danger: readable(*values.get("danger")?, lightest, 0xffffff, 4.5),
        })
    }
}

impl Default for Colors {
    fn default() -> Self {
        Self::parse("background = \"#17191c\"\nsurface = \"#25282d\"\ntext = \"#eef0f4\"\ndim_text = \"#b8bfca\"\naccent = \"#a3b8db\"\ndanger = \"#f28b91\"").unwrap()
    }
}

pub struct Watch {
    path: Option<PathBuf>,
    last_check: Option<Instant>,
    current: Option<Colors>,
}

impl Watch {
    pub fn new(path: Option<PathBuf>) -> Self {
        Self { path, last_check: None, current: None }
    }

    pub fn refresh(&mut self) -> Option<Colors> {
        if self.last_check.is_some_and(|time| time.elapsed() < Duration::from_secs(1)) {
            return None;
        }
        self.last_check = Some(Instant::now());
        let path = self.path.as_ref()?;
        // A missing or partially written palette keeps the last usable colors.
        let contents = std::fs::read_to_string(path).ok()?;
        let colors = Colors::parse(&contents)?;
        if self.current == Some(colors) {
            return None;
        }
        self.current = Some(colors);
        Some(colors)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn palette(background: u32, accent: u32) -> String {
        format!("background = \"#{background:06x}\"\nsurface = \"#{background:06x}\"\ntext = \"#444444\"\ndim_text = \"#777777\"\naccent = \"#{accent:06x}\"\ndanger = \"#aa0000\"")
    }

    #[test]
    fn stays_dark_and_readable_for_light_dark_and_extreme_wallpapers() {
        for background in [0, 0xffffff, 0xfaf0d2, 0x19190d, 0x102540] {
            for accent in [0, 0xffffff, 0xddc77e, 0xff0000, 0x00ff00, 0x0000ff] {
                let c = Colors::parse(&palette(background, accent)).unwrap();
                assert!(luminance(c.background) <= 0.012);
                assert!(luminance(c.surface) <= 0.025);
                for foreground in [c.text, c.secondary, c.accent, c.danger] {
                    assert!(contrast(foreground, c.surface) >= 4.5);
                    assert!(contrast(foreground, c.selected) >= 4.5);
                }
                assert!(contrast(0xffffff, c.bubble) >= 4.5);
            }
        }
    }

    #[test]
    fn rejects_partial_malformed_and_duplicate_palettes() {
        assert!(Colors::parse("background = \"#ffffff\"").is_none());
        assert!(Colors::parse(&palette(0, 0).replace("#000000", "#oops00")).is_none());
        assert!(Colors::parse(&(palette(0, 0) + "\naccent = \"#ffffff\"")).is_none());
        assert_eq!(Colors::parse(&palette(0x19190d, 0xddc77e)).unwrap().accent, 0xddc77e);
    }

    #[test]
    fn follows_atomic_replacements_and_preserves_last_good_palette() {
        let folder = std::env::temp_dir().join(format!("jasette-palette-{}", std::process::id()));
        std::fs::create_dir_all(&folder).unwrap();
        let path = folder.join("palette.toml");
        let mut watch = Watch::new(Some(path.clone()));
        assert!(watch.refresh().is_none());
        std::fs::write(&path, palette(0, 0xddc77e)).unwrap();
        watch.last_check = None;
        assert_eq!(watch.refresh().unwrap().accent, 0xddc77e);
        let replacement = folder.join("new.toml");
        std::fs::write(&replacement, palette(0, 0x99ccff)).unwrap();
        std::fs::rename(replacement, &path).unwrap();
        watch.last_check = None;
        assert_eq!(watch.refresh().unwrap().accent, 0x99ccff);
        std::fs::write(&path, "partial").unwrap();
        watch.last_check = None;
        assert!(watch.refresh().is_none());
        assert_eq!(watch.current.unwrap().accent, 0x99ccff);
        std::fs::remove_dir_all(folder).unwrap();
    }
}
