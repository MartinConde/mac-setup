# mac-setup

One profile file generates an AeroSpace + SketchyBar desktop. Read `README.md` first.

## How to make a change

- A personal change (workspaces, shortcuts, apps, optional features): edit `profile.toml` only.
- A change to how the setup works or looks for everyone: edit `setup` or `src/`.
- Never edit `~/.aerospace.toml` or `~/.config/sketchybar` directly. `./setup apply` overwrites them.
- Apply with `./setup apply`. It backs up the installed files, reloads AeroSpace and SketchyBar, and updates BetterTouchTool if the profile uses it.
- A new profile option needs a comment in `profiles/example.toml` and, if it is a feature, a row in the README table.

## Check your work

- `./setup build` must finish without warnings you did not expect. Read the diff of `build/` against the installed files before applying.
- After `./setup apply`: `aerospace list-workspaces --all` and `sketchybar --query bar` must answer. Ask the user to try any new shortcut or gesture; synthetic key presses do not trigger BetterTouchTool.
- Tell the user plainly what you could not verify yourself.

## Rules

- This repo is public. No names, emails, home paths or machine-specific values in tracked files. Use `$HOME`. `profile.toml` and `build/` are gitignored; keep them that way. In the author's checkout `profile.toml` is a symlink to the tracked `profiles/main.toml`, so profile edits there show up in `git diff`.
- Apps are written by name in the profile; `setup` resolves bundle ids. A name that cannot be resolved is skipped with a warning.
- Keep it small: Python standard library only, no option without a user asking for it.

## Gotchas

- The `aerospace` CLI refuses to run outside a terminal when a command can read stdin. Scripts and BetterTouchTool actions pass `--no-stdin` to `aerospace workspace next|prev`.
- BetterTouchTool is changed through its URL scheme (`btt://add_new_trigger`, `btt://delete_trigger`). Its AppleScript interface can time out.
- Windows with large minimum sizes overlap when too many are tiled on one workspace. Float them or spread them out.
- The native menu bar is hidden by a helper that uses a private macOS API. If a macOS update breaks it, `src/helpers/native_menu.m` is the place to look.
