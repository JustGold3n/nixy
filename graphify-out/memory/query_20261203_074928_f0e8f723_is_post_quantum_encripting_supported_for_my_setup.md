---
type: "query"
date: "2026-12-03T07:49:28.328740+00:00"
question: "is post quantum encripting supported for my setup?"
contributor: "graphify"
outcome: "dead_end"
source_nodes: ["Keep mutable bridge databases in a live, SOPS-unlocked gocryptfs vault."]
---

# Q: is post quantum encripting supported for my setup?

## Answer

Expanded from original query via graph vocab: [sops, gocryptfs, encrypted, vault]. Graph located the SOPS-unlocked gocryptfs storage implementation, but did not establish the Nix configuration or cryptographic capabilities; direct source and runtime verification was required. nixtop has OpenSSH 10.6p2 with ML-KEM and sntrup hybrid key exchange, OpenSSL 3.6.5 with ML-KEM support, age 1.3.2 with age-keygen -pq, and SOPS 3.13.3. All three laptop SOPS YAML files use classical X25519 age recipients. Zen 1.26t uses Gecko 161.0.1 and no explicit post-quantum disabling preferences were found; negotiated TLS was not verified. LUKS is configured, but its actual cipher and key size were not verified. The standard ssh -G check failed on ownership/permissions of the systemd include inside the sandbox; ssh -F /dev/null -G confirms compiled default hybrid preference only. No configuration or secrets were changed.

## Outcome

- Signal: dead_end

## Source Nodes

- Keep mutable bridge databases in a live, SOPS-unlocked gocryptfs vault.