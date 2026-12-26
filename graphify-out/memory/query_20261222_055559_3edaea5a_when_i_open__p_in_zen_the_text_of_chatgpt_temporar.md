---
type: "query"
date: "2026-12-22T05:55:59.708741+00:00"
question: "when i open :p in zen the text of ChatGPT temporary window should be white"
contributor: "graphify"
outcome: "dead_end"
---

# Q: when i open :p in zen the text of ChatGPT temporary window should be white

## Answer

Expanded query tokens from graph vocabulary: browser, profile, wallpaper. The graph did not locate the Zen Nix profile; graphify update reports Nix files have no supported extractor. Source inspection located the :p search alias in home/gui/zen-browser/profile.nix and the installed browser markup confirmed #urlbar-search-mode-indicator-title and .searchmode-switcher-title as engine label selectors. Added white text for both label variants in the profile userChrome CSS.

## Outcome

- Signal: dead_end