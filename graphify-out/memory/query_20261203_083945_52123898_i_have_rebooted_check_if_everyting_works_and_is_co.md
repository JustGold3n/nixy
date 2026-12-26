---
type: "query"
date: "2026-12-03T08:39:45.913446+00:00"
question: "I have rebooted check if everyting works and is correct"
contributor: "graphify"
outcome: "useful"
source_nodes: ["Nixtop desktop and laptop", "Keep mutable bridge databases in a live, SOPS-unlocked gocryptfs vault."]
---

# Q: I have rebooted check if everyting works and is correct

## Answer

Expanded from graph vocabulary: [nixtop, sops, encrypted, vault]. Post-reboot nixtop booted and current generations both point to rwhwis4hmbhrpiq11zk2ni3d36sj9rml, version 26.05.20261202.02c2b5b. All three deployed SOPS files exactly match repository ciphertexts, have one hybrid age1pq1 recipient and an mlkem768x25519 envelope, and decrypt successfully. Six user-owned installed secrets exactly match decrypted source values, owners and modes. The root-only login-password-hash has correct owner and mode; direct comparison was unavailable because sudo requires authentication. Persistent age keyring retains old and PQ identities, is mode 0600, and home/persist paths reference the same file. Tuimessenger backend, notifications, gocryptfs storage mount, KeePassXC and Suzuha are healthy. SSH configuration parses and prefers mlkem768x25519-sha256. System has no failed units; user session is degraded by an unmanaged bare Electron autostart entry at ~/.config/autostart/electron.desktop crashing with SIGILL. Other boot diagnostics include missing plugdev group in 70-u2f.rules, duplicate D-Bus registrations, ACPI and Bluetooth warnings. No configuration was changed or services restarted during the audit.

## Outcome

- Signal: useful

## Source Nodes

- Nixtop desktop and laptop
- Keep mutable bridge databases in a live, SOPS-unlocked gocryptfs vault.