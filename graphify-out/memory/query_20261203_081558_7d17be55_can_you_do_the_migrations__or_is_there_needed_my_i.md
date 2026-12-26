---
type: "query"
date: "2026-12-03T08:15:58.662531+00:00"
question: "Can you do the migrations, or is there needed my input"
contributor: "graphify"
outcome: "useful"
source_nodes: ["Keep mutable bridge databases in a live, SOPS-unlocked gocryptfs vault."]
---

# Q: Can you do the migrations, or is there needed my input

## Answer

Migrated nixtop hosts/laptop/secrets/secrets.yaml, tuimessenger.yaml, and tuimessenger-storage.yaml to a single hybrid ML-KEM-768 plus X25519 age recipient each. Rotated every SOPS data key and verified unchanged decrypted JSON. Old-only identity failed to decrypt all PQ candidates before installing the new identity. Appended the new PQ identity under a file lock to the persistent age keyring, preserving its inode, original private identity, and 0600 permissions; /home and /persist paths reference the same bind-mounted file. Installed boot-time sops-nix decryptor passed a synthetic PQ canary; generated nixtop manifests validated. nix fmt check, nix flake check, and nixos-rebuild build passed. Activation pending user choice because the built system also includes a pre-existing Vesktop upgrade. No secret values or private keys were written to repository or logs. Historical ciphertext remains classically encrypted.

## Outcome

- Signal: useful

## Source Nodes

- Keep mutable bridge databases in a live, SOPS-unlocked gocryptfs vault.