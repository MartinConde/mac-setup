"""The shortcut card: a static page the shortcut_card helper shows over the desktop."""
from html import escape

MODIFIERS = {"ctrl": "⌃", "alt": "⌥", "shift": "⇧", "cmd": "⌘"}
LEGEND = {"⌥": "Option", "⇧": "Shift", "⌃": "Control", "⌘": "Command", "⇪": "Caps Lock"}
KEYS = {
    "left": "←", "right": "→", "up": "↑", "down": "↓", "minus": "−", "equal": "=", "slash": "/",
    "backslash": "\\", "comma": ",", "period": ".", "semicolon": ";", "quote": "'", "backtick": "`",
    "leftSquareBracket": "[", "rightSquareBracket": "]", "tab": "Tab", "space": "Space",
    "enter": "↩", "backspace": "⌫", "esc": "Esc",
}

CSS = """\
  * { box-sizing: border-box; margin: 0; }
  html, body { background: transparent; }
  body {
    width: 700px; padding: 18px 20px 14px;
    font: 13px/1 -apple-system, "SF Pro Text", sans-serif;
    color: #c8ccca; -webkit-font-smoothing: antialiased;
  }
  .cols { display: grid; grid-template-columns: 286px 1fr; column-gap: 28px; }
  .cols > div + div { border-left: 1px solid #232826; padding-left: 28px; }
  h2 {
    font-size: 10px; font-weight: 600; letter-spacing: .09em; text-transform: uppercase;
    color: #7f9186; margin: 0 0 8px;
  }
  section + section { margin-top: 16px; }
  .row { display: flex; align-items: center; justify-content: space-between; height: 26px; }
  .keys { display: flex; gap: 4px; }
  kbd {
    font: 500 12px/1 -apple-system, sans-serif; color: #e3ece1;
    min-width: 22px; height: 22px; padding: 0 6px;
    display: inline-flex; align-items: center; justify-content: center;
    background: #1c211f; border: 1px solid #303633; border-bottom-color: #3b423e;
    border-radius: 5px;
  }
  .ws { display: flex; align-items: center; height: 26px; }
  .n {
    width: 20px; height: 20px; border-radius: 5px; margin-right: 10px;
    display: inline-flex; align-items: center; justify-content: center;
    font-size: 11px; font-weight: 600; color: #e3ece1; background: #35463d;
  }
  .n.temp { background: transparent; border: 1px dashed #4a5a51; color: #aab9af; }
  .name { width: 84px; font-weight: 500; color: #edf1e9; }
  .what { color: #8b938f; font-size: 12px; }
  .apps { display: grid; grid-template-columns: 1fr 1fr; }
  .app { display: flex; align-items: center; height: 26px; }
  .app .keys { margin-right: 10px; }
  .notes { margin-top: 14px; font-size: 11.5px; line-height: 1.55; color: #8b938f; }
  .notes b { font-weight: 500; color: #aab9af; }
  footer {
    margin-top: 14px; padding-top: 10px; border-top: 1px solid #232826;
    display: flex; justify-content: space-between; font-size: 11px; color: #6f7773;
  }
  footer span + span { margin-left: 14px; }
"""


def caps(keys, covered):
    """AeroSpace notation to keycap labels, modifiers in macOS order."""
    parts = keys.split("-")
    mods = [MODIFIERS[p] for p in MODIFIERS if p in parts]
    out = []
    for p in (p for p in parts if p not in MODIFIERS):
        if p == "{n}":
            out.append(f"{covered[0]}–{covered[-1]}" if len(covered) > 1 else covered[0])
        elif p == "{dir}":
            out += ["←", "↑", "↓", "→"]
        else:
            out.append(KEYS.get(p, p.upper() if len(p) == 1 else p.capitalize()))
    return [m for m in MODIFIERS.values() if m in mods] + out


def kbds(labels):
    return '<span class="keys">' + "".join(f"<kbd>{escape(k)}</kbd>" for k in labels) + "</span>"


def listing(items):
    return items[0] if len(items) == 1 else ", ".join(items[:-1]) + " and " + items[-1]


def render(profile, rows, bundle_id):
    used = set()
    left, groups = [], {}
    for r in rows:
        labels = caps(r["keys"], r["covered"])
        used.update(labels)
        groups.setdefault(r["group"], []).append(
            f'      <div class="row">{escape(r["label"])}{kbds(labels)}</div>')
    for group, lines in groups.items():
        left.append(f"    <section>\n      <h2>{escape(group)}</h2>\n" + "\n".join(lines) + "\n    </section>")

    workspaces = profile["workspace"]
    right = ["    <section>\n      <h2>Where things live</h2>\n" + "\n".join(
        f'      <div class="ws"><span class="n{" temp" if w.get("when_used") else ""}">{escape(w["key"])}</span>'
        f'<span class="name">{escape(w["name"])}</span><span class="what">{escape(w.get("note", ""))}</span></div>'
        for w in workspaces) + "\n    </section>"]
    tool = profile.get("bettertouchtool", {})
    if tool.get("swipe"):
        right.append('    <section>\n      <h2>Trackpad</h2>\n      <div class="row">Next / previous workspace'
                     f'{kbds(["3-finger swipe"])}</div>\n    </section>')
    apps = [(k, name) for k, name in tool.get("app_keys", {}).items() if bundle_id(name)]
    if apps:
        used.add("⇪")
        right.append('    <section>\n      <h2>Jump to app · hold Caps Lock</h2>\n      <div class="apps">\n' + "\n".join(
            f'        <div class="app">{kbds(["⇪", k.upper()])}{escape(name)}</div>' for k, name in apps)
            + "\n      </div>\n    </section>")

    notes = []
    if any(w.get("when_used") for w in workspaces):
        notes.append("<b>Dashed</b> workspaces show in the bar only while in use.")
    homes = [f"{listing(w['apps'])} open on {w['key']}" for w in workspaces if w.get("apps")]
    if "game_mode" in profile:
        homes.append(f"games on {profile['game_mode']['workspace']}")
    if homes:
        notes.append(escape("; ".join(homes)) + ".")
    if profile.get("floating"):
        notes.append(escape(listing(profile["floating"])) + " float.")
    external = [w["key"] for w in workspaces if w.get("display") == "external"]
    if external:
        notes.append(f"<b>External display:</b> {escape(listing(external))} move{'s' if len(external) == 1 else ''} to it.")
    if notes:
        right.append('    <div class="notes">\n      ' + "<br>\n      ".join(notes) + "\n    </div>")

    legend = "".join(f"<span>{m} {name}</span>" for m, name in LEGEND.items() if m in used)
    close = next((r for r in rows if r.get("action") == "shortcut-card"), None)
    close = f"{''.join(caps(close['keys'], []))} to close" if close else ""
    return f"""<!doctype html>
<html lang="en">
<meta charset="utf-8">
<title>Shortcuts</title>
<style>
{CSS}</style>
<div class="cols">
  <div>
{chr(10).join(left)}
  </div>
  <div>
{chr(10).join(right)}
  </div>
</div>
<footer>
  <div>{legend}</div>
  <div>{escape(close)}</div>
</footer>
</html>
"""
