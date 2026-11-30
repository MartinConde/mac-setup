# mac-setup

A keyboard-driven macOS desktop, generated from one profile file:

- [AeroSpace](https://github.com/nikitabobko/AeroSpace) tiles windows into named workspaces.
- [SketchyBar](https://github.com/FelixKratz/SketchyBar) replaces the menu bar with workspace buttons, status items and a shortcut card.
- Optional: [BetterTouchTool](https://folivora.ai) adds trackpad swipes between workspaces and Caps Lock app keys.

## Install

Needs an Apple silicon Mac and [Homebrew](https://brew.sh). The Homebrew installer also adds the Xcode command line tools, which build the bar's small native helpers.

```sh
git clone <this repo> ~/code/mac-setup
cd ~/code/mac-setup
./install.sh
```

`install.sh` installs the Homebrew packages, creates `profile.toml` from `profiles/example.toml` if you have none, applies it, and lists the few steps macOS only lets you do by hand.

## Change something

Edit `profile.toml`, then run:

```sh
./setup apply
```

The profile holds your workspaces, keyboard shortcuts, floating apps and the optional features. Comments in the file explain each part. `profile.toml` is yours and is not committed. To keep yours in git, move it into `profiles/` and replace `profile.toml` with a symlink to it, as `profiles/main.toml` is here.

The shortcut card (`?` in the bar) is built from the same shortcut list, so it always matches your bindings.

`./setup build` writes the generated files to `build/` without installing them.

## Optional features

Each is a section in the profile. Remove the section to turn the feature off.

| Section | Needs | Adds |
| --- | --- | --- |
| `[bettertouchtool]` | BetterTouchTool | Three-finger swipe between workspaces, Caps Lock + letter to jump to an app |
| `[thaw]` | [Thaw](https://github.com/stonerl/Thaw) | A button that shows hidden menu bar icons |
| `[game_mode]` | An external display | One workspace keeps the external display for games |
| `[chat_layout]` | | A fixed order for three apps on one workspace |

## Using a coding agent

Open this folder in a coding agent such as Claude Code or Codex and say what you want, for example "add a workspace for music" or "make Caps Lock + S open Slack". `AGENTS.md` tells it how the setup works; `CLAUDE.md` links to it.

## Layout

| Path | What |
| --- | --- |
| `profile.toml` | Your setup (not committed) |
| `profiles/example.toml` | Starting point for a new profile |
| `profiles/main.toml` | The author's own profile, as a second example |
| `LICENSE` | MIT |
| `setup` | Generator: `build` and `apply` |
| `src/` | Templates, bar plugins and native helper sources |
| `install.sh`, `Brewfile` | First-time install |
