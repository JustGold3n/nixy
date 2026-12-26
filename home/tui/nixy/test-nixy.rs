use nixy_tools::{Result, checked};
use serde_json::{Value, json};
use std::{
    fs,
    io::{Read, Write},
    os::fd::FromRawFd,
    path::Path,
    process::{Command, Output},
    time::{Duration, Instant},
};

const MOCKS: &[&str] = &[
    "sudo",
    "nix",
    "nixos-rebuild",
    "nix-collect-garbage",
    "nix-env",
    "systemctl",
    "journalctl",
    "amane",
    "powerprofilesctl",
    "battery-charge",
    "keepawake",
    "fixture-editor",
    "hostname",
    "fzf",
];

fn mock(name: &str, args: &[std::ffi::OsString]) -> Result {
    let args: Vec<_> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    let record = json!({
        "program": name, "args": args,
        "cwd": std::env::current_dir()?.to_string_lossy(),
        "remote": std::env::var("NIX_REMOTE").ok(),
    });
    let mut file = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(std::env::var_os("NIXY_TEST_RECORD").ok_or("missing record")?)?;
    writeln!(file, "{record}")?;
    let mut code = std::env::var("NIXY_TEST_STATUS")
        .unwrap_or("0".into())
        .parse()?;
    if name == "systemctl" && args.iter().any(|s| s == "is-active") {
        if std::env::var_os("NIXY_TEST_DAEMON_FAILED").is_some()
            && args.iter().any(|s| s == "nix-daemon.service")
        {
            code = 3;
        } else if !args.iter().any(|s| s == "--quiet") {
            println!("active");
        }
    } else if name == "hostname" {
        println!("fixture-host");
    } else if name == "powerprofilesctl" && args == ["get"] {
        println!("balanced");
    } else if name == "fzf" {
        let mut entries = String::new();
        std::io::stdin().read_to_string(&mut entries)?;
        code = std::env::var("NIXY_TEST_FZF_STATUS")
            .unwrap_or("0".into())
            .parse()?;
        if args.iter().any(|a| a == "--query=security") {
            code = 130;
        }
        if code == 0 {
            let action = std::env::var("NIXY_TEST_FZF_ACTION").unwrap_or("logs security".into());
            let row = entries
                .lines()
                .find(|row| row.split('\t').next() == Some(action.as_str()))
                .unwrap_or(&action);
            println!("security\n{row}");
        }
    }
    std::process::exit(code);
}

fn terminal(command: &mut Command) -> Result<Output> {
    let (mut master, mut slave) = (0, 0);
    if unsafe {
        libc::openpty(
            &mut master,
            &mut slave,
            std::ptr::null_mut(),
            std::ptr::null(),
            std::ptr::null(),
        )
    } != 0
    {
        return Err(std::io::Error::last_os_error().into());
    }
    let mut master = unsafe { fs::File::from_raw_fd(master) };
    let slave = unsafe { fs::File::from_raw_fd(slave) };
    let mut child = command
        .stdin(slave.try_clone()?)
        .stdout(slave.try_clone()?)
        .stderr(slave)
        .spawn()?;
    master.write_all(b"\n")?;
    let mut stdout = Vec::new();
    // Drain concurrently so a full terminal buffer cannot block the child.
    let reader = std::thread::spawn(move || {
        let mut buffer = [0; 4096];
        while let Ok(count) = master.read(&mut buffer) {
            if count == 0 {
                break;
            }
            stdout.extend_from_slice(&buffer[..count]);
        }
        stdout
    });
    // Drop the parent's terminal handles before waiting for EOF.
    command
        .stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null());
    let deadline = Instant::now() + Duration::from_secs(5);
    loop {
        if let Some(status) = child.try_wait()? {
            return Ok(Output {
                status,
                stdout: reader.join().unwrap(),
                stderr: Vec::new(),
            });
        }
        if Instant::now() > deadline {
            child.kill()?;
            child.wait()?;
            return Err("nixy terminal interaction timed out".into());
        }
        std::thread::sleep(Duration::from_millis(10));
    }
}

fn run() -> Result {
    let args: Vec<_> = std::env::args_os().collect();
    let name = Path::new(&args[0]).file_name().unwrap().to_string_lossy();
    if MOCKS.contains(&name.as_ref()) {
        return mock(&name, &args[1..]);
    }
    if args.len() == 2 && args[1] == "--help" {
        println!("Usage: test-nixy /path/to/nixy");
        return Ok(());
    }
    if args.len() != 2 {
        return Err("Usage: test-nixy /path/to/nixy".into());
    }
    let binary = fs::canonicalize(&args[1])?;
    let scratch = tempfile::tempdir()?;
    let root = scratch.path();
    let home = root.join("home with spaces '$(touch INJECTION_MARKER)");
    let repo = home.join(".config/nixos");
    fs::create_dir_all(&repo)?;
    checked(Command::new("git").args(["init", "-q"]).arg(&repo))?;
    fs::write(repo.join("flake.nix"), "{}\n")?;
    checked(
        Command::new("git")
            .arg("-C")
            .arg(&repo)
            .args(["add", "flake.nix"]),
    )?;
    fs::write(
        repo.join("local-secret.txt"),
        "test credential, not a real secret\n",
    )?;
    let before = fs::read(repo.join(".git/index"))?;
    let bin = root.join("bin");
    fs::create_dir(&bin)?;
    for name in MOCKS {
        std::os::unix::fs::symlink(std::env::current_exe()?, bin.join(name))?;
    }
    let record = root.join("commands.jsonl");
    let path = format!("{}:{}", bin.display(), std::env::var("PATH")?);
    let command = || {
        let mut command = Command::new(&binary);
        command
            .current_dir(root)
            .env("HOME", &home)
            .env("PATH", &path)
            .env("NIXY_TEST_RECORD", &record)
            // The package prepends its real fzf to PATH; override it in Bash.
            .env("NIXY_TEST_BIN", &bin)
            .env("BASH_FUNC_fzf%%", "() { \"$NIXY_TEST_BIN/fzf\" \"$@\"; }")
            .env("NO_COLOR", "1")
            .env_remove("NIXY_CONFIG_DIR")
            .env_remove("NIXY_HOST")
            .env_remove("GH_TOKEN")
            .env_remove("GITHUB_TOKEN");
        command
    };
    let records = || -> Vec<Value> {
        fs::read_to_string(&record)
            .unwrap_or_default()
            .lines()
            .map(|line| serde_json::from_str(line).unwrap())
            .collect()
    };
    let clear = || fs::write(&record, "").unwrap();
    let assert_call = |program: &str, expected: &[&str]| {
        let rows = records();
        assert_eq!(rows.len(), 1, "expected one command, got {rows:?}");
        assert_eq!(rows[0]["program"], program);
        assert_eq!(rows[0]["args"], json!(expected));
    };
    let extras = [
        "--option",
        "test-setting",
        "two words",
        "*",
        "",
        "$(touch INJECTION_MARKER)",
    ];
    for (action, verb) in [
        ("test", "test"),
        ("rebuild", "switch"),
        ("boot", "boot"),
        ("build", "build"),
    ] {
        clear();
        checked(command().arg(action).args(extras))?;
        let mut expected = if action == "build" {
            vec!["build"]
        } else {
            vec!["env", "NIX_REMOTE=daemon", "nixos-rebuild", verb]
        };
        expected.extend(["--flake", ".#nixtop", "--no-update-lock-file"]);
        expected.extend(extras);
        assert_call(
            if action == "build" {
                "nixos-rebuild"
            } else {
                "sudo"
            },
            &expected,
        );
        assert_eq!(records()[0]["cwd"], repo.to_string_lossy().as_ref());
        if action == "build" {
            assert_eq!(records()[0]["remote"], "daemon");
        }
        assert_eq!(
            fs::read(repo.join(".git/index"))?,
            before,
            "Git index changed"
        );
    }
    println!(
        "PASS: nixtop targeting, literal arguments, build without sudo, and untouched Git index"
    );

    clear();
    checked(
        command()
            .args(["--host", "fixture-host", "--config"])
            .arg(&repo)
            .arg("test"),
    )?;
    assert_call(
        "sudo",
        &[
            "env",
            "NIX_REMOTE=daemon",
            "nixos-rebuild",
            "test",
            "--flake",
            ".#fixture-host",
            "--no-update-lock-file",
        ],
    );
    clear();
    checked(command().arg("check").arg("--show-trace"))?;
    assert_call(
        "nix",
        &["flake", "check", "--no-update-lock-file", "--show-trace"],
    );
    clear();
    checked(command().args(["update", "nixpkgs"]))?;
    assert_call("nix", &["flake", "update", "nixpkgs"]);
    println!("PASS: explicit host/config overrides and targeted input updates");

    clear();
    checked(command().arg("gc"))?;
    assert_call("sudo", &["nix-collect-garbage"]);
    for action in ["prune", "rollback"] {
        clear();
        assert!(!command().arg(action).output()?.status.success());
        assert!(records().is_empty(), "unconfirmed {action} ran a command");
    }
    clear();
    checked(command().args(["prune", "14d", "--yes"]))?;
    let rows = records();
    assert_eq!(rows.len(), 2);
    assert_eq!(rows[0]["program"], "sudo");
    assert_eq!(
        rows[0]["args"],
        json!(["nix-collect-garbage", "--delete-older-than", "14d"])
    );
    assert_eq!(rows[1]["program"], "nix-collect-garbage");
    assert_eq!(rows[1]["args"], json!(["--delete-older-than", "14d"]));
    clear();
    checked(command().args(["rollback", "--yes"]))?;
    assert_call(
        "sudo",
        &[
            "env",
            "NIX_REMOTE=daemon",
            "nixos-rebuild",
            "switch",
            "--rollback",
        ],
    );
    for bad in [
        vec!["prune", "0d", "--yes"],
        vec!["prune", "-d", "--yes"],
        vec!["prune", "7d", "14d", "--yes"],
        vec!["gc", "-d"],
        vec!["power", "invalid"],
        vec!["battery", "invalid"],
        vec!["desktop", "invalid"],
        vec!["--host", "bad#host", "test"],
    ] {
        clear();
        assert!(
            !command().args(&bad).output()?.status.success(),
            "accepted {bad:?}"
        );
        assert!(
            records().is_empty(),
            "invalid arguments ran a command: {bad:?}"
        );
    }
    println!("PASS: GC preserves generations, pruning requires consent and valid retention");

    for (arguments, program, expected) in [
        (
            vec!["desktop", "restart"],
            "systemctl",
            vec!["--user", "restart", "suzuha.service"],
        ),
        (
            vec!["desktop", "settings"],
            "amane",
            vec!["ipc", "call", "settings"],
        ),
        (
            vec!["desktop", "clipboard"],
            "amane",
            vec!["ipc", "call", "clipboard", "show"],
        ),
        (
            vec!["battery", "panel"],
            "amane",
            vec!["ipc", "call", "utility", "show", "battery"],
        ),
        (vec!["battery", "care"], "battery-charge", vec!["care"]),
        (
            vec!["power", "power-saver"],
            "powerprofilesctl",
            vec!["set", "power-saver"],
        ),
        (vec!["keepawake", "toggle"], "keepawake", vec!["toggle"]),
        (
            vec!["logs", "desktop", "-f"],
            "journalctl",
            vec![
                "--user",
                "-b",
                "-u",
                "suzuha.service",
                "-n",
                "80",
                "--no-pager",
                "-f",
            ],
        ),
        (
            vec!["listgen"],
            "nix-env",
            vec!["-p", "/nix/var/nix/profiles/system", "--list-generations"],
        ),
        (
            vec!["cb"],
            "sudo",
            vec!["/run/current-system/bin/switch-to-configuration", "boot"],
        ),
    ] {
        clear();
        checked(command().args(arguments))?;
        assert_call(program, &expected);
    }
    clear();
    checked(
        command()
            .args(["edit", "file with spaces.nix"])
            .env("VISUAL", "fixture-editor --wait"),
    )?;
    assert_call("fixture-editor", &["--wait", "file with spaces.nix"]);
    println!("PASS: desktop, battery, power, logs, editor and legacy aliases");

    for arguments in [
        vec!["help"],
        vec!["--help"],
        vec![],
        vec!["preview", "prune"],
    ] {
        clear();
        assert!(command().args(arguments).output()?.status.success());
        assert!(records().is_empty(), "help or preview ran a system command");
    }
    assert!(
        !command()
            .args(["preview", "$(touch INJECTION_MARKER)"])
            .output()?
            .status
            .success()
    );
    clear();
    let preview = command()
        .args(["--host", "fixture-target", "preview", "build"])
        .output()?;
    assert!(preview.status.success());
    assert!(String::from_utf8_lossy(&preview.stdout).contains("Build target: fixture-target"));
    let preview = command()
        .args(["--host", "fixture-target", "preview", "gc"])
        .output()?;
    let preview = String::from_utf8_lossy(&preview.stdout);
    assert!(preview.contains("Runs on this machine"));
    assert!(!preview.contains("fixture-target"));
    assert!(records().is_empty());

    let output = terminal(&mut command())?;
    assert!(output.status.success(), "{output:?}");
    let rows = records();
    assert_eq!(rows.len(), 3);
    assert_eq!(rows[0]["program"], "fzf");
    assert!(
        rows[0]["args"]
            .as_array()
            .unwrap()
            .contains(&json!("--color=bw"))
    );
    assert_eq!(rows[1]["program"], "journalctl");
    assert!(
        rows[1]["args"]
            .as_array()
            .unwrap()
            .contains(&json!("vulnix-scan.service"))
    );
    assert_eq!(rows[2]["program"], "fzf");
    assert!(
        rows[2]["args"]
            .as_array()
            .unwrap()
            .contains(&json!("--query=security"))
    );

    clear();
    let output = terminal(command().env("NIXY_TEST_STATUS", "42"))?;
    assert!(output.status.success());
    assert!(String::from_utf8_lossy(&output.stdout).contains("Action exited with status 42"));
    assert_eq!(records().last().unwrap()["program"], "fzf");
    for action in ["menu", "power"] {
        for (code, expected) in [(1, 0), (130, 0), (2, 2)] {
            clear();
            let output = terminal(
                command()
                    .arg(action)
                    .env("NIXY_TEST_FZF_STATUS", code.to_string()),
            )?;
            assert_eq!(output.status.code(), Some(expected), "{action}: {output:?}");
            assert!(
                records()
                    .iter()
                    .all(|row| row["program"] == "fzf" || row["args"] == json!(["get"]))
            );
        }
    }
    clear();
    let output = terminal(command().env("NIXY_TEST_FZF_ACTION", "$(touch INJECTION_MARKER)"))?;
    assert!(!output.status.success());
    assert_eq!(
        records().len(),
        1,
        "forged menu selection executed a command"
    );
    println!(
        "PASS: preview scope, terminal dispatch, preserved search, monochrome, cancellation and menu errors"
    );

    assert!(command().arg("doctor").output()?.status.success());
    assert!(
        !command()
            .arg("doctor")
            .env("NIXY_TEST_DAEMON_FAILED", "1")
            .output()?
            .status
            .success()
    );
    fs::write(repo.join("untracked.nix"), "{}\n")?;
    assert!(!command().arg("doctor").output()?.status.success());
    assert_eq!(
        command()
            .arg("test")
            .env("NIXY_TEST_STATUS", "42")
            .output()?
            .status
            .code(),
        Some(42)
    );
    assert!(!command().arg("unknown").output()?.status.success());
    assert!(!root.join("INJECTION_MARKER").exists());
    assert!(!repo.join("INJECTION_MARKER").exists());
    assert_eq!(fs::read(repo.join(".git/index"))?, before);
    println!("PASS: read-only help/previews, health diagnostics, exit codes and injection checks");
    Ok(())
}
fn main() {
    nixy_tools::main_result(run());
}
