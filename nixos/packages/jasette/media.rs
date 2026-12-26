use std::io;
use std::path::Path;
use std::process::{Command, Stdio};

pub fn image_native(mime: &str) -> bool {
    matches!(
        mime,
        "image/jpeg" | "image/png" | "image/webp" | "image/gif"
    )
}

fn player(path: &Path, image: bool, limit: (u32, u32)) -> Command {
    let mut command = Command::new("ffplay");
    command
        // The player belongs to the Flatpak runtime, rather than the Nix closure.
        .env_remove("LD_LIBRARY_PATH")
        .env("SDL_VIDEODRIVER", "wayland")
        .env("SDL_VIDEO_WAYLAND_WMCLASS", "net.jasette.Jasette.media")
        .args([
            "-autoexit",
            "-loglevel",
            "error",
            "-window_title",
            "Jasette Media",
            "-protocol_whitelist",
            "file",
        ]);
    command.args([
        "-vf",
        &format!(
            "scale=w='min(iw,{})':h='min(ih,{})':force_original_aspect_ratio=decrease",
            limit.0.max(1),
            limit.1.max(1)
        ),
    ]);
    if image {
        command.args(["-loop", "0"]);
    }
    command.arg("-i").arg(path);
    command
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null());
    command
}

pub fn ouvrir(path: &Path, image: bool, limit: (u32, u32)) -> io::Result<()> {
    let mut child = player(path, image, limit).spawn()?;
    std::thread::spawn(move || {
        let _ = child.wait();
    });
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_supported_images_use_the_native_viewer() {
        for mime in ["image/jpeg", "image/png", "image/webp", "image/gif"] {
            assert!(image_native(mime));
        }
        for mime in [
            "image/heic",
            "image/bmp",
            "image/svg+xml",
            "video/mp4",
            "application/pdf",
        ] {
            assert!(!image_native(mime));
        }
    }

    #[test]
    fn playback_is_local_and_keeps_paths_as_one_argument() {
        let path = Path::new("/tmp/-a video;$(touch unwanted).mp4");
        let command = player(path, false, (3000, 1200));
        let args: Vec<_> = command.get_args().collect();
        assert_eq!(args[args.len() - 2], "-i");
        assert_eq!(args.last().unwrap(), &path.as_os_str());
        assert!(
            args.windows(2)
                .any(|a| a == ["-protocol_whitelist", "file"])
        );
        assert!(!args.contains(&std::ffi::OsStr::new("-loop")));
        assert!(args.windows(2).any(|a| a
            == [
                "-vf",
                "scale=w='min(iw,3000)':h='min(ih,1200)':force_original_aspect_ratio=decrease"
            ]));
        let env: Vec<_> = command.get_envs().collect();
        assert!(env.contains(&(std::ffi::OsStr::new("LD_LIBRARY_PATH"), None)));
        assert!(
            env.iter()
                .any(|(key, value)| key == &"SDL_VIDEO_WAYLAND_WMCLASS"
                    && *value == Some(std::ffi::OsStr::new("net.jasette.Jasette.media")))
        );
        let still = player(Path::new("/tmp/photo.bmp"), true, (3000, 1200));
        assert!(
            still
                .get_args()
                .collect::<Vec<_>>()
                .windows(2)
                .any(|a| a == ["-loop", "0"])
        );
    }
}
