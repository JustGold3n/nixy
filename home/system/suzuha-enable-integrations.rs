use nixy_tools::{Result, atomic_write};
use std::path::Path;

fn enable(state: &Path, marker: &str, names: &[&str]) -> Result {
    let marker = state.join(marker);
    if marker.exists() {
        return Ok(());
    }
    let settings = state.join("settings");
    let old = match std::fs::read_to_string(&settings) {
        Ok(value) => value,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => String::new(),
        Err(error) => return Err(error.into()),
    };
    let mut keys: Vec<_> = names
        .iter()
        .map(|name| format!("integration_{name}"))
        .collect();
    keys.sort();
    let mut lines: Vec<_> = old
        .lines()
        .filter(|line| !keys.iter().any(|key| line.split('=').next() == Some(key)))
        .map(str::to_owned)
        .collect();
    lines.extend(keys.iter().map(|key| format!("{key}=true")));
    atomic_write(&settings, format!("{}\n", lines.join("\n")))?;
    std::fs::write(marker, "")?;
    Ok(())
}

fn migrate_herdr(state: &Path) -> Result {
    let marker = state.join("herdr-sessions-enabled");
    if marker.exists() {
        return Ok(());
    }
    let settings = state.join("settings");
    let old = std::fs::read_to_string(&settings)?;
    let has_herdr = old.lines().any(|line| line.starts_with("command_herdr="));
    let mut lines = Vec::new();
    for line in old.lines() {
        match line.split_once('=') {
            Some(("integration_tmux", _)) => {}
            Some(("command_tmux", value)) if !has_herdr => {
                lines.push(format!("command_herdr={value}"));
            }
            Some(("command_tmux", _)) => {}
            _ => lines.push(line.to_owned()),
        }
    }
    atomic_write(&settings, format!("{}\n", lines.join("\n")))?;
    std::fs::write(marker, "")?;
    Ok(())
}

fn run() -> Result {
    let args: Vec<_> = std::env::args_os().skip(1).collect();
    if args.len() == 1 && args[0] == "--help" {
        println!("Usage: suzuha-enable-integrations STATE_DIR CONFIG_DIR [--herdr]");
        return Ok(());
    }
    let herdr = args.len() == 3 && args[2] == "--herdr";
    if args.len() != 2 && !herdr {
        return Err("Usage: suzuha-enable-integrations STATE_DIR CONFIG_DIR [--herdr]".into());
    }
    let state = Path::new(&args[0]);
    std::fs::create_dir_all(state)?;
    let mut integrations = vec![
        "gtk", "terminal", "neovim", "vesktop", "spotify", "btop", "cava",
    ];
    if !herdr {
        integrations.push("tmux");
    }
    enable(state, "theme-integrations-enabled", &integrations)?;
    enable(state, "neovim-wallpaper-enabled", &["neovim"])?;
    if herdr {
        migrate_herdr(state)?;
    }
    let palette = state.join("terminal-colors-foot.ini");
    match std::fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(palette)
    {
        Ok(mut file) => {
            use std::io::Write;
            file.write_all(b"# Populated by Suzuha at startup.\n")?;
        }
        Err(error) if error.kind() == std::io::ErrorKind::AlreadyExists => {}
        Err(error) => return Err(error.into()),
    }
    std::fs::create_dir_all(Path::new(&args[1]).join("vesktop/settings"))?;
    Ok(())
}
fn main() {
    nixy_tools::main_result(run());
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn herdr_migration_preserves_preferences_and_is_idempotent() -> Result {
        let dir = tempfile::tempdir()?;
        let settings = dir.path().join("settings");
        std::fs::write(
            &settings,
            "other=value\ncommand_tmux=false\nintegration_tmux=true\n",
        )?;
        migrate_herdr(dir.path())?;
        assert_eq!(
            std::fs::read_to_string(&settings)?,
            "other=value\ncommand_herdr=false\n"
        );
        std::fs::write(&settings, "command_herdr=true\n")?;
        migrate_herdr(dir.path())?;
        assert_eq!(std::fs::read_to_string(&settings)?, "command_herdr=true\n");
        Ok(())
    }

    #[test]
    fn herdr_migration_keeps_an_existing_herdr_preference() -> Result {
        let dir = tempfile::tempdir()?;
        let settings = dir.path().join("settings");
        std::fs::write(&settings, "command_tmux=false\ncommand_herdr=true\n")?;
        migrate_herdr(dir.path())?;
        assert_eq!(std::fs::read_to_string(&settings)?, "command_herdr=true\n");
        Ok(())
    }

    #[test]
    fn migration_preserves_other_settings_and_subsequent_changes() -> Result {
        let dir = tempfile::tempdir()?;
        let settings = dir.path().join("settings");
        std::fs::write(&settings, "other=value\nintegration_gtk=false\n")?;
        enable(dir.path(), "marker", &["gtk", "neovim"])?;
        assert_eq!(
            std::fs::read_to_string(&settings)?,
            "other=value\nintegration_gtk=true\nintegration_neovim=true\n"
        );
        std::fs::write(&settings, "integration_gtk=false\n")?;
        enable(dir.path(), "marker", &["gtk"])?;
        assert_eq!(
            std::fs::read_to_string(settings)?,
            "integration_gtk=false\n"
        );
        Ok(())
    }
}
