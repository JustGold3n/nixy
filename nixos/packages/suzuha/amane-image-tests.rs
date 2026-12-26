use super::*;
use std::time::{Duration, Instant};

#[test]
fn decoded_images_fit_gpu_limits_without_changing_the_source() {
    let folder = std::env::temp_dir().join(format!("amane-image-test-{}", std::process::id()));
    std::fs::create_dir_all(&folder).unwrap();

    for (width, height, expected) in [
        (9200, 2, (8192, 1)),
        (2, 9200, (1, 8192)),
        (9200, 1, (8192, 1)),
        (64, 32, (64, 32)),
    ] {
        let path = folder.join(format!("{width}x{height}.png"));
        let file = std::fs::File::create(&path).unwrap();
        let mut encoder = png::Encoder::new(file, width, height);
        encoder.set_color(ColorType::Rgba);
        let mut writer = encoder.write_header().unwrap();
        writer
            .write_image_data(&vec![255; (width * height * 4) as usize])
            .unwrap();
        writer.finish().unwrap();

        assert!(load(&path, None, 0).is_none());
        let started = Instant::now();
        let bitmap = loop {
            if let Some(bitmap) = load(&path, None, 0) {
                break bitmap;
            }
            assert!(
                started.elapsed() < Duration::from_secs(5),
                "image never decoded"
            );
            std::thread::sleep(Duration::from_millis(5));
        };
        assert_eq!((bitmap.width(), bitmap.height()), expected);
        assert_eq!(bitmap.pixels.len(), (expected.0 * expected.1 * 4) as usize);
        assert!(bitmap.pixels.iter().all(|&channel| channel == 255));
        let source = read(&path).unwrap();
        assert_eq!((source.width(), source.height()), (width, height));
        std::fs::remove_file(path).unwrap();
    }
    std::fs::remove_dir(folder).unwrap();
}

#[test]
fn symbolic_tints_preserve_alpha_and_keep_each_palette_and_original_separate() {
    let folder = std::env::temp_dir().join(format!("amane-icon-tint-test-{}", std::process::id()));
    std::fs::create_dir_all(&folder).unwrap();
    let path = folder.join("test-symbolic.png");
    let original = [10, 20, 30, 128, 40, 50, 60, 255];
    let mut encoder = png::Encoder::new(std::fs::File::create(&path).unwrap(), 2, 1);
    encoder.set_color(ColorType::Rgba);
    let mut writer = encoder.write_header().unwrap();
    writer.write_image_data(&original).unwrap();
    writer.finish().unwrap();

    let decoded = |tint| {
        let started = Instant::now();
        loop {
            if let Some(bitmap) = load_tinted(&path, None, 0, tint) {
                break bitmap;
            }
            assert!(started.elapsed() < Duration::from_secs(5), "icon never decoded");
            std::thread::sleep(Duration::from_millis(5));
        }
    };
    let unchanged = decoded(None);
    for color in [Color::rgb(234, 234, 230), Color::rgb(25, 25, 13), Color::rgba(100, 150, 200, 128)] {
        let tinted = decoded(Some(color));
        assert_eq!((tinted.width(), tinted.height()), (2, 1));
        for (pixel, source) in tinted.pixels.chunks_exact(4).zip(original.chunks_exact(4)) {
            assert_eq!(&pixel[..3], &[color.red(), color.green(), color.blue()]);
            assert_eq!(pixel[3], (u16::from(source[3]) * u16::from(color.alpha()) / 255) as u8);
        }
    }
    assert_eq!(unchanged.pixels.as_slice(), original);
    assert_eq!(decoded(None).pixels.as_slice(), original);
    std::fs::remove_dir_all(folder).unwrap();
}
