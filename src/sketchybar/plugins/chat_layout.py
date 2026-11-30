#!/opt/homebrew/bin/python3
"""Keep three apps in a fixed order on one workspace, once per monitor/window change, without changing focus."""
import fcntl
import json
import re
import subprocess
from pathlib import Path

AEROSPACE = "/opt/homebrew/bin/aerospace"
WORKSPACE = "@@WORKSPACE@@"
APPS = (@@APPS@@)
CACHE = Path.home() / ".cache/aerospace-chat-layout"


def run(*args):
    return subprocess.check_output([AEROSPACE, *args], text=True, stderr=subprocess.DEVNULL, timeout=8).strip()


def windows():
    return json.loads(run("list-windows", "--workspace", WORKSPACE, "--json", "--format",
        "%{window-id} %{app-bundle-id} %{monitor-name} %{window-parent-container-layout} %{window-is-fullscreen}"))


def apply_layout(ids, laptop):
    first, _, last = map(str, ids)
    run("flatten-workspace-tree", "--workspace", WORKSPACE)
    run("layout", "--workspace", WORKSPACE, "--root", "h_tiles")
    # Establish the APPS order regardless of initial order.
    for _ in range(2):
        run("move", "--window-id", first, "--boundaries-action", "stop", "left")
    for _ in range(2):
        run("move", "--window-id", last, "--boundaries-action", "stop", "right")
    if laptop:
        run("join-with", "--window-id", first, "right")
    run("balance-sizes", "--workspace", WORKSPACE)


def main():
    CACHE.mkdir(parents=True, exist_ok=True)
    with (CACHE / "lock").open("w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return
        rows = windows()
        # Do not rearrange compose windows, dialogs, extra windows or manually floated apps.
        if len(rows) != 3 or {r["app-bundle-id"] for r in rows} != set(APPS):
            return
        if any(r["window-parent-container-layout"] == "floating" or
               str(r["window-is-fullscreen"]).lower() == "true" for r in rows):
            return
        ids = [next(r["window-id"] for r in rows if r["app-bundle-id"] == app) for app in APPS]
        monitor = rows[0]["monitor-name"]
        laptop = bool(re.search(r"built-in|color lcd", monitor, re.I))
        state = {"monitor": monitor, "ids": ids, "laptop": laptop}
        path = CACHE / "state.json"
        try:
            previous = json.loads(path.read_text())
        except (OSError, ValueError):
            previous = None
        if previous == state:
            return
        # On first install, keep the user's existing external layout.
        if previous is not None or laptop:
            apply_layout(ids, laptop)
        temporary = path.with_suffix(".tmp")
        temporary.write_text(json.dumps(state))
        temporary.replace(path)


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.SubprocessError, ValueError, KeyError):
        # AeroSpace may be restarting or a monitor disconnect may be in progress.
        # Leave the state unchanged so the next refresh can retry.
        pass
