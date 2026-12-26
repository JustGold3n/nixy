# Neovim

The Neovim configuration is built with [nvf](https://github.com/notashelf/nvf) and exposed as a standalone flake output.
It can be used in three ways: run it directly, import it into another flake's home-manager setup, or use it as part of this config.

## Run directly

No installation needed:

```sh
nix run github:anotherhadi/nixy#nvim
```

## Use in another flake

Add this repo as an input:

```nix
inputs.nixy.url = "github:anotherhadi/nixy";
```

Then import the home-manager module in your home configuration:

```nix
{ inputs, ... }: {
  imports = [ inputs.nixy.homeManagerModules.nvim ];
}
```

## What's included

| File            | Description                                                            |
| --------------- | ---------------------------------------------------------------------- |
| `options.nix`   | Core settings: wallpaper-colored Catppuccin, clipboard, indentation, folds |
| `wallpaper.lua` | Loads Suzuha's palette at startup and updates open editors when it changes |
| `modules.nix`  | Shared module list for Home Manager and standalone builds |
| `languages.nix`, `languages/` | Syntax, formatting, language selection, LSP, and diagnostics |
| `keymaps.nix`, `keymaps/` | Ordered binding groups for editing, terminals, interface, shell commands, and navigation (leader: `space`) |
| `picker.nix`    | Snacks picker and explorer                                             |
| `snacks.nix`    | Snacks extras: image preview, zen mode, git signs, statuscolumn        |
| `utils.nix`     | Bufferline, lualine, copilot, lazygit, toggleterm, autocomplete        |
| `mini.nix`      | Mini.nvim suite: ai, clue, comment, diff, git, icons, indentscope, jump2d, pairs, starter, statusline, surround |

## Rust diagnostics

Open Rust projects with `vim` or `nvim`; both use this configuration.
Rust-analyzer checks unsaved edits with a 100 ms change debounce, including its
experimental and style diagnostics. Diagnostics update in Insert mode, show signs
and underlines, and expand messages on the current line. Errors take priority over
warnings.

Saving runs Clippy across the workspace and all targets, including tests, examples,
and benchmarks, with `all`, `pedantic`, and `nursery` lint groups. Compiler-backed
checks, including borrow checking and Clippy, still require saving. Build scripts
and procedural macros remain enabled; a separate analyzer target directory avoids
competing with terminal builds at the cost of extra disk space.

Experimental diagnostics and the stricter Clippy groups can produce false positives
or opinionated suggestions. Use `#[allow(clippy::lint_name)]` for intentional code.
Cargo features follow the project defaults; enable additional
features per project rather than globally combining potentially incompatible ones.

## Astro development

The development packages include Bun for package management and Node.js for tooling.
Create a project with:

```sh
bun create astro my-site
cd my-site
bun run dev
```

Keep Astro and its dependencies in the project. For command-line type checking:

```sh
bun add -D @astrojs/check typescript@6
bun run astro check
bun run build
```

`astro check` currently requires TypeScript 5 or 6; TypeScript 7 does not provide
the JavaScript API used by Astro's language tools.

Open `.astro` files with `vim` or `nvim`. Astro's language server provides completion,
diagnostics, hover information, and navigation. It uses the project's TypeScript SDK
when compatible and falls back to the Nix-provided SDK otherwise. Treesitter supplies
syntax highlighting, and Prettier includes the Astro plugin. Formatting runs on save;
press `<Space>lf` to format manually. TypeScript, HTML, CSS, and Tailwind CSS support
are also enabled.
