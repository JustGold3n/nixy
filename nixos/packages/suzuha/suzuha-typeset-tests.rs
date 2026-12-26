use super::*;

#[test]
fn the_full_confirmation_warning_fits_at_narrow_and_regular_widths() {
    let theme = crate::theme::for_mode(Some(false));
    for width in [200.0, 240.0, 320.0, 620.0] {
        let text_width = width - PADDING.left - PADDING.right - 28.0;
        let required = warning(&theme).height_in(text_width) + 16.0;
        assert!(field_height(&theme, width, true) >= required);
        assert_eq!(field_height(&theme, width, false), FIELD_HEIGHT);
    }
    assert!(field_height(&theme, 200.0, true) > field_height(&theme, 620.0, true));
}

#[test]
fn visible_rows_reserve_the_wrapped_warning_height() {
    let theme = crate::theme::for_mode(Some(false));
    let fixed_height = FIXED_HEIGHT + field_height(&theme, 200.0, true) - FIELD_HEIGHT;
    for height in [360.0, 480.0, 720.0, 1200.0] {
        let screen = Region { x: 0.0, y: 0.0, width: 280.0, height };
        let rows = visible_rows(screen, 100, fixed_height);
        assert!(rows > 0);
        assert!(fixed_height + rows as f32 * ROW_HEIGHT <= height - 60.0);
    }
}
