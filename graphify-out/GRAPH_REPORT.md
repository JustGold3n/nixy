# Graph Report - nixos  (2026-12-25)

## Corpus Check
- 108 files · ~49,530 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 260 file(s) not represented in the graph (top: .nix 196, .patch 53, (none) 2)
- WARNING: 260 of 374 files seen (70%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 1118 nodes · 2076 edges · 64 communities (48 shown, 16 thin omitted)
- Extraction: 97% EXTRACTED · 3% INFERRED · 0% AMBIGUOUS · INFERRED: 66 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `9ddcf0b6`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- nixy.sh
- amane-bluetooth-tests.rs
- Nixy Configuration Documentation
- Browser and File Desktop
- Self-Hosted Server Dashboard
- Nixy System Desktop
- Development and Media Desktop
- tools.rs
- Nixy Banner Identity
- Nixy Logo Design
- Project Funding
- suzuha-clipboard.rs
- suzuha-tray.rs
- amane-tray.rs
- wallpaper.rs
- system-notifications/watch.rs
- suzuha-fingerprint.rs
- suzuha-status.rs
- super
- amane-background-effect.rs
- cursor.rs
- ig.go
- wallpaper.lua
- Q: is post quantum encripting supported for my setup?
- events.py
- ui.rs
- search.test.js
- Updates
- NixOS Validation
- downloads.rs
- nixy-tools
- test-termfilechooser.rs
- suzuha-battery-care.rs
- TouchpadFirmwareTests
- Parser
- Q: Can you do the migrations, or is there needed my input
- policy.rs
- dell-touchpad-firmware.sh
- enhancer-autoconfig.js
- amane-notification-code.rs
- Secure Boot on nixtop
- JASETTE.md
- suzuha-calendar-events.rs
- Q: I have rebooted check if everyting works and is correct
- Q: then fix it
- CalendarTests
- validateEdit
- suzuha-enable-integrations.rs
- desktop-notifications-test.go
- discord-test.go
- desktop-notifications.go
- suzuha-glass-region.rs
- path
- suzuha-private-dir.rs
- Session
- Q: when i open :p in zen the text of ChatGPT temporary window should be white
- media.rs
- inject-exec.rs
- test-chooser.rs

## God Nodes (most connected - your core abstractions)
1. `Updates` - 14 edges
2. `Popup` - 14 edges
3. `nixy.sh script` - 13 edges
4. `CalendarTests` - 12 edges
5. `TouchpadFirmwareTests` - 12 edges
6. `WATCHER` - 11 edges
7. `Session` - 10 edges
8. `StartupTests` - 10 edges
9. `build_release()` - 10 edges
10. `update()` - 10 edges

## Surprising Connections (you probably didn't know these)
- `run()` --calls--> `clear()`  [INFERRED]
  home/tui/nixy/test-nixy.rs → nixos/packages/suzuha/suzuha-clipboard.rs
- `execute_action()` --calls--> `checked()`  [INFERRED]
  home/system/niri/tools.rs → rust/lib.rs
- `read()` --calls--> `checked()`  [INFERRED]
  home/system/niri/tools.rs → rust/lib.rs
- `run()` --calls--> `checked()`  [INFERRED]
  home/system/wallpaper-cursor/cursor.rs → rust/lib.rs
- `run()` --calls--> `atomic_write()`  [INFERRED]
  home/system/wallpaper-cursor/cursor.rs → rust/lib.rs

## Import Cycles
- 1-file cycle: `nixos/packages/suzuha/amane-tray.rs -> nixos/packages/suzuha/amane-tray.rs`
- 1-file cycle: `nixos/packages/suzuha/suzuha-fingerprint.rs -> nixos/packages/suzuha/suzuha-fingerprint.rs`
- 1-file cycle: `nixos/packages/suzuha/amane-background-effect.rs -> nixos/packages/suzuha/amane-background-effect.rs`
- 2-file cycle: `nixos/packages/suzuha/amane-tray.rs -> nixos/packages/suzuha/suzuha-tray.rs -> nixos/packages/suzuha/amane-tray.rs`

## Hyperedges (group relationships)
- **Nixy Declarative Configuration** — agents_nix_flake_repository, readme_nixy_configuration_system, docs_neovim_nvf_standalone_output, docs_server_cloudflare_nixos_server, docs_themes_theme_definition_system [INFERRED 0.85]

## Communities (64 total, 16 thin omitted)

### Community 0 - "nixy.sh"
Cohesion: 0.26
Nodes (16): battery_status(), confirm(), die(), doctor(), field(), help_text(), menu(), need() (+8 more)

### Community 1 - "amane-bluetooth-tests.rs"
Cohesion: 0.12
Nodes (5): first_index_applies_to_every_root_and_local_icons_keep_priority(), Fixture, selected_theme_still_precedes_hicolor(), steam_icons_use_system_index_and_largest_local_size(), SlowBluez

### Community 2 - "Nixy Configuration Documentation"
Cohesion: 0.06
Nodes (33): Graphify-First Codebase Workflow, NixOS and Home Manager Flake, Repository Guidelines, Validation and Security Workflow, Browsers and mail, Changing the structure, Configuration map, Desktop and default applications (+25 more)

### Community 3 - "Browser and File Desktop"
Cohesion: 0.31
Nodes (9): Cyber directory containing tmp and wordlists, Tiled NixOS desktop screenshot, Grouped bookmarks for tools, entertainment, social media, information security, documentation, and personal services, Home directory containing Cyber, Desktop, dev, Documents, Downloads, Projects, and other folders, Dark browser start page dashboard, Colored terminal ASCII art, Three-pane terminal file manager, Dark themed tiled desktop layout (+1 more)

### Community 4 - "Self-Hosted Server Dashboard"
Cohesion: 0.28
Nodes (9): Core self-hosted services status, Dark minimal dashboard theme, Self-hosted server dashboard screenshot, DNS statistics forbidden error state, Glance dashboard, Clock weather markets and news widgets, Media and download automation stack, anotherhadi/nixy repository widget (+1 more)

### Community 5 - "Nixy System Desktop"
Cohesion: 0.36
Nodes (8): Large desktop clock widget, Minimal dark NixOS desktop environment, Customized NixOS desktop screenshot, Monochrome misty mountain wallpaper, NixOS system information terminal, Nixy command menu, Nixy rebuild, test, update, garbage collection, boot cleanup, and generation listing actions, Top workspace and system status bar

### Community 6 - "Development and Media Desktop"
Cohesion: 0.29
Nodes (8): Dark purple desktop theme, Tiled terminal desktop screenshot, Terminal music player interface, Nix flake code editor, Recently played tracks library, NixOS repository file explorer, Two-column tiling window layout, Centered workspace and system status bar

### Community 7 - "tools.rs"
Cohesion: 0.15
Nodes (21): action_args(), array(), ask(), catalog(), choose(), context(), data(), display() (+13 more)

### Community 8 - "Nixy Banner Identity"
Cohesion: 0.60
Nodes (5): Nixy banner image, Nix snowflake symbol, Nixy visual identity, nixy wordmark, Pastel pink and blue cloud background

### Community 9 - "Nixy Logo Design"
Cohesion: 0.40
Nodes (5): Angular interlocking geometric arms, Repository logo image, Stylized Nix snowflake symbol, Pink and purple gradient palette, Rounded black square background

### Community 11 - "suzuha-clipboard.rs"
Cohesion: 0.09
Nodes (20): clear(), CLIPHIST, copy(), copy_text(), Database, decode(), deletion_is_single_flight_and_failure_preserves_entries(), deletion_only_removes_the_isolated_test_database() (+12 more)

### Community 12 - "suzuha-tray.rs"
Cohesion: 0.10
Nodes (13): Item, click(), close(), dismiss(), icon(), icons(), image(), ipc() (+5 more)

### Community 13 - "amane-tray.rs"
Cohesion: 0.09
Nodes (22): activate(), alive(), call(), CONNECTION, endpoint(), entries(), find_icon(), icon_folder() (+14 more)

### Community 14 - "wallpaper.rs"
Cohesion: 0.27
Nodes (10): Colors, contrast(), darken(), follows_atomic_replacements_and_preserves_last_good_palette(), luminance(), mix(), palette(), readable() (+2 more)

### Community 15 - "system-notifications/watch.rs"
Cohesion: 0.08
Nodes (31): ACTIVE, ADAPTER, bluetooth_state(), BLUEZ, changes(), charger_only_notifies_on_external_power_changes(), daemon_restart_rebaselines_and_bursts_debounce(), DEVICE (+23 more)

### Community 16 - "suzuha-fingerprint.rs"
Cohesion: 0.15
Nodes (15): cancellation_interrupts_a_blocked_helper(), failed_scan_is_retried_without_keyboard_interaction(), fingerprint_can_win_while_password_is_pending(), Lock, PAMTESTER, password_failure_keeps_scanner_available(), password_retry_interrupts_a_stuck_scan_and_allows_a_fresh_scan(), password_success_cancels_fingerprint_and_old_scans_cannot_unlock_again() (+7 more)

### Community 17 - "suzuha-status.rs"
Cohesion: 0.12
Nodes (9): card(), edge(), fill(), tint(), SIZE, START, SWEEP, THICKNESS (+1 more)

### Community 18 - "super"
Cohesion: 0.05
Nodes (17): main(), mock(), MOCKS, run(), terminal(), Edition, only_the_requested_edit_confirms(), rejection_allows_retry_and_ignores_other_edits() (+9 more)

### Community 19 - "amane-background-effect.rs"
Cohesion: 0.08
Nodes (7): Effect, OpenWindow, WaylandState, Input, Pending, WaylandState, with_token()

### Community 20 - "cursor.rs"
Cohesion: 0.17
Nodes (16): accent(), cache_is_complete_bounded_and_preserves_user_themes_and_aliases(), fixture(), generate(), hls(), IMAGE, MAGIC, main() (+8 more)

### Community 21 - "ig.go"
Cohesion: 0.18
Nodes (5): confirmsInstagramEdit(), mergeInstagramEdit(), TestInstagramEditConfirmation(), TestInstagramHistoryPreservesConfirmedEdits(), TestInstagramRecentFetchAfterPreload()

### Community 22 - "wallpaper.lua"
Cohesion: 0.83
Nodes (3): accents(), apply(), color()

### Community 23 - "Q: is post quantum encripting supported for my setup?"
Cohesion: 0.40
Nodes (4): Answer, Outcome, Q: is post quantum encripting supported for my setup?, Source Nodes

### Community 25 - "events.py"
Cohesion: 0.06
Nodes (35): count(), focus(), message(), niri(), build_release(), client_running(), deploy(), expression() (+27 more)

### Community 27 - "ui.rs"
Cohesion: 0.21
Nodes (7): Secret, dialog(), execute(), main(), output(), run(), secret_goes_only_to_helper_stdin()

### Community 28 - "search.test.js"
Cohesion: 0.08
Nodes (16): assert, fs, source, vm, assert, fs, source, vm (+8 more)

### Community 30 - "NixOS Validation"
Cohesion: 0.40
Nodes (4): NixOS Validation, Reporting, Safety rules, Workflow

### Community 31 - "downloads.rs"
Cohesion: 0.13
Nodes (9): Downloads, filename(), fixture(), full_file_is_copied_and_aliases_do_not_truncate_the_source(), original_path(), previews_are_never_saved_as_originals_and_stale_paths_are_ignored(), save(), suggested_names_preserve_extensions_and_strip_paths() (+1 more)

### Community 33 - "test-termfilechooser.rs"
Cohesion: 0.21
Nodes (7): Backend, DESTINATION, Fixture, main(), OBJECT, picker(), run()

### Community 34 - "suzuha-battery-care.rs"
Cohesion: 0.09
Nodes (19): BATTERY, Charge, CONTROL, detail(), level_icon(), mode_button(), number(), PowerProfiles (+11 more)

### Community 37 - "Q: Can you do the migrations, or is there needed my input"
Cohesion: 0.40
Nodes (4): Answer, Outcome, Q: Can you do the migrations, or is there needed my input, Source Nodes

### Community 38 - "policy.rs"
Cohesion: 0.16
Nodes (13): AC, applies_custom_before_thresholds_and_clears_auth(), BATTERY, FIRMWARE, fixture(), invalid_inputs_and_unplugged_full_charge_cannot_write(), is_care(), prompt_lifecycle_remembers_brief_unplug_and_busy_lock() (+5 more)

### Community 42 - "amane-notification-code.rs"
Cohesion: 0.10
Nodes (8): extract(), numeric_alphanumeric_and_grouped_codes(), plain_text(), unrelated_numbers_hidden_content_and_expiry_are_ignored(), valid_code(), export(), export(), exit_code()

### Community 43 - "Secure Boot on nixtop"
Cohesion: 0.33
Nodes (5): Approved firmware enrollment and reboot, Approved installation, Prepare and validate, Recovery, Secure Boot on nixtop

### Community 45 - "suzuha-calendar-events.rs"
Cohesion: 0.10
Nodes (8): Event, event_row(), Events, import_accepts_empty_and_unicode_events_and_rejects_invalid_data(), IMPORTER, parse(), refresh(), view()

### Community 46 - "Q: I have rebooted check if everyting works and is correct"
Cohesion: 0.40
Nodes (4): Answer, Outcome, Q: I have rebooted check if everyting works and is correct, Source Nodes

### Community 47 - "Q: then fix it"
Cohesion: 0.40
Nodes (4): Answer, Outcome, Q: then fix it, Source Nodes

### Community 51 - "validateEdit"
Cohesion: 0.16
Nodes (5): Pont, english_replaces_french_and_untranslated_service_details(), message(), editError(), validateEdit()

### Community 52 - "suzuha-enable-integrations.rs"
Cohesion: 0.36
Nodes (8): enable(), herdr_migration_keeps_an_existing_herdr_preference(), herdr_migration_preserves_preferences_and_is_idempotent(), main(), migrate_herdr(), migration_preserves_other_settings_and_subsequent_changes(), run(), atomic_write()

### Community 53 - "desktop-notifications-test.go"
Cohesion: 0.25
Nodes (10): notificationBureau, reglagesBureau, Serveur, bureauEssai(), garderBureauEssai(), TestDesktopNotificationArgumentsAreLiteral(), TestDesktopNotificationPreviewAndInvalidSettings(), TestDesktopNotificationPrivacyAndMessageFilters() (+2 more)

### Community 54 - "discord-test.go"
Cohesion: 0.18
Nodes (3): editTransport, TestValidateEdit(), TestEditUsesNativePatchAndKeepsOriginalOnRejection()

### Community 55 - "desktop-notifications.go"
Cohesion: 0.36
Nodes (3): configurerClientLocal(), lireReglagesLocaux(), TestLocalDesktopPairing()

### Community 56 - "suzuha-glass-region.rs"
Cohesion: 0.40
Nodes (5): blur_region(), covered(), distance(), marching_matches_every_pixel_through_merging_and_moving_panels(), separated_panels_leave_gap_and_rounded_corners_clear()

### Community 58 - "suzuha-private-dir.rs"
Cohesion: 0.07
Nodes (20): api_key(), capture(), capture_from(), command(), main(), native_selector_waits_for_its_completed_crop_and_cleans_up(), niri_request(), notify() (+12 more)

### Community 60 - "Q: when i open :p in zen the text of ChatGPT temporary window should be white"
Cohesion: 0.50
Nodes (3): Answer, Outcome, Q: when i open :p in zen the text of ChatGPT temporary window should be white

### Community 61 - "media.rs"
Cohesion: 0.36
Nodes (3): ouvrir(), playback_is_local_and_keeps_paths_as_one_argument(), player()

### Community 62 - "inject-exec.rs"
Cohesion: 0.43
Nodes (4): inject(), main(), replaces_multiple_blocks_and_strips_nested_markers(), run()

### Community 63 - "test-chooser.rs"
Cohesion: 0.53
Nodes (4): check(), main(), Options, run()

## Knowledge Gaps
- **23 isolated node(s):** `NIXY_CONFIG_DIR`, `NIXY_HOST`, `nixy-tools`, `Hadi Donation Page`, `Funding Configuration` (+18 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 349 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **16 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Work-memory lessons

**Preferred sources** — corroborated by past sessions; start here.
- `Nixtop desktop and laptop` (2× useful, score=1.292846689)

**Known dead ends** — questions that led nowhere; don't re-derive.
- "is post quantum encripting supported for my setup?" -> `Keep mutable bridge databases in a live, SOPS-unlocked gocryptfs vault.`
- "when i open :p in zen the text of ChatGPT temporary window should be white"

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Updates` connect `Updates` to `events.py`?**
  _High betweenness centrality (0.032) - this node is a cross-community bridge._
- **What connects `NIXY_CONFIG_DIR`, `NIXY_HOST`, `nixy-tools` to the rest of the system?**
  _23 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `amane-bluetooth-tests.rs` be split into smaller, more focused modules?**
  _Cohesion score 0.12318840579710146 - nodes in this community are weakly interconnected._
- **Why does `Event` connect `suzuha-calendar-events.rs` to `amane-background-effect.rs`?**
  _High betweenness centrality (0.020) - this node is a cross-community bridge._
- **Should `Nixy Configuration Documentation` be split into smaller, more focused modules?**
  _Cohesion score 0.06031746031746032 - nodes in this community are weakly interconnected._
- **Why does `StartupTests` connect `Session` to `events.py`?**
  _High betweenness centrality (0.015) - this node is a cross-community bridge._
- **Should `tools.rs` be split into smaller, more focused modules?**
  _Cohesion score 0.14942528735632185 - nodes in this community are weakly interconnected._