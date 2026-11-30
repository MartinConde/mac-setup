"""BetterTouchTool triggers: three-finger swipes between workspaces and Caps Lock app keys."""
import json
import subprocess
import sys
import time
import uuid
from urllib.parse import quote

# Fixed namespace, so a trigger keeps its UUID across runs and apply replaces it instead of adding a copy.
NAMESPACE = uuid.UUID("6f3c2a4e-9b1d-5e7f-8a2c-4d6b8e0f1a3c")
HYPER = 1966080  # ctrl+alt+shift+cmd, what the Caps Lock hyper key sends
SHELL = "/bin/bash:::-c:::-:::"
# macOS virtual key codes (ANSI layout); BTTLayoutIndependentChar keeps other layouts working.
KEYCODES = {
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
    "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38,
    "k": 40, "n": 45, "m": 46,
}


def shell(script):
    return [{"BTTPredefinedActionType": 206, "BTTShellTaskActionScript": script, "BTTShellTaskActionConfig": SHELL}]


def trigger(description, **fields):
    return {"BTTUUID": str(uuid.uuid5(NAMESPACE, description)).upper(),
            "BTTTriggerTypeDescription": description, **fields}


def triggers(cfg, bundle_id):
    out = []
    if cfg.get("swipe"):
        for kind, name, direction in ((100, "Left", "next"), (101, "Right", "prev")):
            out.append(trigger(f"mac-setup: {direction} workspace", BTTTriggerType=kind,
                               BTTTriggerClass="BTTTriggerTypeTouchpadAll",
                               BTTTriggerTypeDescriptionReadOnly=f"3 Finger Swipe {name}",
                               BTTActionsToExecute=shell(f"/opt/homebrew/bin/aerospace workspace --no-stdin --wrap-around {direction}")))
    keys = []
    for key, app in cfg.get("app_keys", {}).items():
        key = key.lower()
        if key not in KEYCODES:
            print(f"warning: app key must be a letter, skipped: {key}", file=sys.stderr)
            continue
        if bid := bundle_id(app):
            keys.append(trigger(f"mac-setup: Caps Lock + {key.upper()}", BTTTriggerType=0,
                                BTTTriggerClass="BTTTriggerTypeKeyboardShortcut", BTTTriggerOnDown=1,
                                BTTShortcutKeyCode=KEYCODES[key], BTTShortcutModifierKeys=HYPER,
                                BTTLayoutIndependentChar=key, BTTActionsToExecute=shell(f"/usr/bin/open -b {bid}")))
    if keys:
        # Caps Lock becomes the hyper key; a tap still toggles Caps Lock.
        out.append(trigger("mac-setup: Caps Lock hyper key", BTTTriggerType=0,
                           BTTTriggerClass="BTTTriggerTypeKeyboardShortcut", BTTTriggerOnDown=1,
                           BTTShortcutKeyCode=1004, BTTShortcutModifierKeys=0,
                           BTTActionsToExecute=[{"BTTPredefinedActionType": 293,
                                                 "BTTAdditionalActionData": {"BTTActionHyperkeyExcludeShift": False}}],
                           BTTActionCategoryHyperKeyRelease=[{"BTTPredefinedActionType": 194}]))
    return out + keys


def apply(cfg, bundle_id):
    # Delete every trigger this tool can create first, so removed keys and swipes do not linger.
    names = [f"mac-setup: Caps Lock + {key.upper()}" for key in KEYCODES]
    names += ["mac-setup: Caps Lock hyper key", "mac-setup: next workspace", "mac-setup: prev workspace"]
    for name in names:
        subprocess.run(["open", "-g", f"btt://delete_trigger/?uuid={trigger(name)['BTTUUID']}"], check=True)
    time.sleep(1)  # BetterTouchTool handles URLs asynchronously; let the deletes land before adding.
    for t in triggers(cfg, bundle_id):
        subprocess.run(["open", "-g", f"btt://add_new_trigger/?json={quote(json.dumps(t), safe='')}"], check=True)
        print(f"BetterTouchTool: {t['BTTTriggerTypeDescription']}")
