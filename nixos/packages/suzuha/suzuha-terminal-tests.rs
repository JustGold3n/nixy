use super::*;

#[test]
fn prompt_palette_tracks_warm_and_cool_wallpaper_accents_in_both_modes() {
    for light in [false, true] {
        for accent in [Color::rgb(0xdd, 0xa9, 0x7e), Color::rgb(0x2b, 0x66, 0x49)] {
            let base = Color::rgb(0x22, 0x22, 0x22);
            let theme = Theme {
                light,
                background: base,
                surface: base,
                hover_surface: base,
                selected_surface: base,
                border: base,
                text: Color::WHITE,
                secondary_text: base,
                muted_text: base,
                accent,
                accent_hover: accent,
                on_accent: base,
                success: base,
                danger: base,
            };
            let colors = colors(&theme);
            let accent = hex(accent);
            // Starship emits SGR 94: bright4 in Foot and color12 in Kitty.
            assert!(foot_config(&theme, &colors)
                .contains(&format!("bright4={}\n", accent.trim_start_matches('#'))));
            assert!(kitty_config(&theme, &colors).contains(&format!("color12 {accent}\n")));
        }
    }
}
