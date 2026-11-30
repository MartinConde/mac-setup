#!/opt/homebrew/bin/python3
"""Compact battery, audio, connectivity and front-app status."""
import os
import re
import subprocess
import sys

SKETCHYBAR = "/opt/homebrew/bin/sketchybar"


def read(*args):
    return subprocess.check_output(args, text=True, timeout=8).strip()


def update(*args):
    subprocess.run([SKETCHYBAR, *args], check=True, timeout=8)


def battery():
    text = read("/usr/bin/pmset", "-g", "batt")
    match = re.search(r"(\d+)%;\s*([^;]+);", text)
    if not match:
        update("--set", "battery", "drawing=off")
        return
    percent, state = int(match[1]), match[2].strip()
    ac = "'AC Power'" in text
    charging = state == "charging"
    symbol = "􀛪" if charging else "􀛨"
    color = "0xffed9c93" if percent <= 10 else "0xffe7c58c" if percent <= 20 else "0xffb8d0bb" if charging else "0xffc8ccca"
    remaining = text.split(";", 2)[-1].split("present:")[0].strip()
    detail = "Power adapter connected" if ac else "Running on battery"
    update("--set", "battery", "drawing=on", f"label={percent}%", f"label.color={color}",
           f"icon={symbol}", f"icon.color={color}",
           "--set", "battery.title", f"label=Battery · {percent}%",
           "--set", "battery.state", f"label={detail} · {state}",
           "--set", "battery.time", f"label={remaining or 'Calculating time remaining'}")


def volume(action):
    if action == "volume.level":
        percent = max(0, min(100, int(float(os.environ["PERCENTAGE"]))))
        read("/usr/bin/osascript", "-e", f"set volume output volume {percent}")
    elif action == "mute":
        read("/usr/bin/osascript", "-e", "set volume output muted not (output muted of (get volume settings))")
    settings = read("/usr/bin/osascript", "-e", "get {output volume, output muted} of (get volume settings)")
    value, muted = settings.split(", ")
    percent = max(0, min(100, int(value)))
    muted = muted == "true"
    symbol = "􀊣" if muted or percent == 0 else "􀊩"
    update("--set", "volume", f"label={'Mute' if muted else str(percent) + '%'}",
           f"icon={symbol}",
           "--set", "volume.level", f"slider.percentage={percent}",
           "--set", "volume.mute", f"label={'Unmute' if muted else 'Mute'}")


def active_app():
    name = os.environ.get("INFO", "") if os.environ.get("SENDER") == "front_app_switched" else ""
    if not name:
        name = read("/opt/homebrew/bin/aerospace", "list-windows", "--focused", "--format", "%{app-name}")
    update("--set", "active_app", f"label={name or 'Desktop'}")


def connectivity():
    # Local reachability avoids remote probes and location permission for SSIDs.
    state = read("/usr/sbin/scutil", "--nwi")
    interfaces = next((line.partition(":")[2].split() for line in state.splitlines()
                       if line.startswith("Network interfaces:")), [])
    physical = [name for name in interfaces if not name.startswith(("utun", "lo", "awdl", "llw"))]
    label = "Offline"
    icon = "􀋦"
    color = "0xffe7c58c"
    if physical:
        ports = read("/usr/sbin/networksetup", "-listallhardwareports")
        wifi = [block.split("Device: ", 1)[1].splitlines()[0]
                for block in ports.split("\n\n") if "Hardware Port: Wi-Fi" in block and "Device: " in block]
        wireless = any(name in wifi for name in physical)
        label = "Wi-Fi" if wireless else "Wired"
        icon = "􀙇" if wireless else "􀤆"
        color = "0xffc8ccca"
    update("--set", "connectivity", f"label={label}", f"icon={icon}",
           f"label.color={color}", f"icon.color={color}")


def main():
    name = os.environ.get("NAME", "")
    sender = os.environ.get("SENDER", "")
    if sender in ("aerospace_workspace_change", "system_will_sleep"):
        update("--set", name, "popup.drawing=off")
        return
    if name == "active_app":
        active_app()
    elif name == "connectivity":
        connectivity()
    elif name == "battery":
        battery()
    else:
        volume("mute" if "mute" in sys.argv[1:] else name)


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.SubprocessError, ValueError, KeyError):
        pass  # Wake and the periodic fallback retry unavailable system services.
