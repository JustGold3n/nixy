---
name: nixos-validation
description: Validate NixOS flakes, system configurations, and Home Manager changes. Use when modifying Nix files, checking configurations, or debugging failed NixOS builds.
---

# NixOS Validation

## Workflow

1. Inspect flake.nix and identify affected hosts.
2. Determine whether Home Manager is integrated or standalone.
3. Review modified Nix files and follow the repository formatter.
4. Run `nix flake check` to validate supported flake outputs.
5. For affected NixOS hosts, run:
   `nixos-rebuild build --flake .#<hostname>`
6. Report errors and suggest minimal fixes.
7. Summarize changes and validation results.

## Safety rules

- Never run `nixos-rebuild switch`, `boot`, or `test`
  without explicit user approval.
- Never change flake.lock unexpectedly.
- Never write plaintext credentials or secrets.
- Prefer minimal, reversible changes.
- Never automatically deploy to remote hosts.
- Do not silently fix unrelated failures.

## Reporting

Include:

- Files changed
- Validation commands executed
- Build results
- Remaining issues
- Recommended next steps
