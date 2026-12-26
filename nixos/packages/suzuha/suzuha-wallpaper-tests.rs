use super::*;
use crate::wallpaper::picker::Picker;

#[test]
fn launcher_cannot_reclaim_focus_while_the_wallpaper_picker_is_shown() {
    let mut overlay = Overlay::new();
    overlay.launcher.shown = true;
    overlay.launcher.progress = Spring::new(1.0);
    let theme = crate::theme::for_mode(Some(false));
    let screen = Region {
        x: 0.0,
        y: 0.0,
        width: 1920.0,
        height: 1080.0,
    };

    Picker::write().shown = true;
    assert!(view(&overlay, &theme, screen).is_none());

    Picker::write().shown = false;
    assert!(view(&overlay, &theme, screen).is_some());
}
