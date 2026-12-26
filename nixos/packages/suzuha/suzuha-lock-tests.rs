use super::*;
use std::time::Instant;

#[test]
fn closing_skips_animation_waits_and_hides_the_desktop_immediately() {
    let started = Instant::now();
    close();
    assert!(started.elapsed() < Duration::from_millis(250));

    {
        let curtain = Curtain::read();
        assert!(curtain.closing);
        assert_eq!(curtain.items.value(), 0.0);
        assert_eq!(curtain.dark.value(), 1.0);
    }

    // Repeated lock requests must leave the current lock alone.
    close();
    let curtain = Curtain::read();
    assert!(curtain.closing);
    assert_eq!(curtain.items.value(), 0.0);
    assert_eq!(curtain.dark.value(), 1.0);
}
