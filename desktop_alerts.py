"""
Forever Gold Router - desktop_alerts.py

Windows notifications for your in-game price alerts.

The addon saves your alerts in WoW's SavedVariables file (when you /reload
or log out) as a short line like  "14047<1500;13468>90000"
(item 14047 below 15s, item 13468 above 9g). sync_trends.py calls
check_alerts() after each sync; when an alert turns on, a Windows
notification pops up. It only notifies again after the alert turned off
and on again, so you are not spammed every hour.
"""
import json
import os
import re
import subprocess
from pathlib import Path

STATE_FILE_NAME = "alerts_state.json"


def find_saved_alerts(game_dir):
    """Read alertsExport from every WoW account's SavedVariables."""
    alerts = {}
    for sv in Path(game_dir).glob("WTF/Account/*/SavedVariables/ForeverGoldRouter.lua"):
        try:
            text = sv.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        m = re.search(r'\["alertsExport"\]\s*=\s*"([^"]*)"', text)
        if not m:
            continue
        for part in filter(None, m.group(1).split(";")):
            rule = re.fullmatch(r"(\d+)([<>])(\d+)", part)
            if rule:
                alerts[part] = (int(rule.group(1)), rule.group(2), int(rule.group(3)))
    return alerts


def money(c):
    g, rest = divmod(int(c), 10000)
    s, cp = divmod(rest, 100)
    return " ".join(x for x in (f"{g}g" if g else "", f"{s}s" if s else "", f"{cp}c" if cp or not (g or s) else "") if x)


def toast(title, body):
    """Show a Windows notification using built-in PowerShell (no installs needed)."""
    script = r"""
$null = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
$xml = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText02)
$texts = $xml.GetElementsByTagName('text')
$null = $texts.Item(0).AppendChild($xml.CreateTextNode($env:FGR_TITLE))
$null = $texts.Item(1).AppendChild($xml.CreateTextNode($env:FGR_BODY))
$toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
$app = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($app).Show($toast)
"""
    env = dict(os.environ, FGR_TITLE=title, FGR_BODY=body)
    flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    try:
        subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", script],
                       env=env, creationflags=flags, timeout=30, capture_output=True)
    except (OSError, subprocess.SubprocessError) as err:
        print(f"  could not show notification: {err}")


def check_alerts(game_dir, data_dir, items, cache):
    """items = {itemID: {"price": copper, ...}} from this sync."""
    if not game_dir:
        return
    alerts = find_saved_alerts(game_dir)
    state_file = Path(data_dir) / STATE_FILE_NAME
    try:
        state = json.loads(state_file.read_text(encoding="utf-8"))
    except (FileNotFoundError, json.JSONDecodeError):
        state = {}
    new_state, fired = {}, 0
    for key, (item_id, op, target) in alerts.items():
        price = (items.get(item_id) or {}).get("price")
        hit = price is not None and (price <= target if op == "<" else price >= target)
        new_state[key] = hit
        if hit and not state.get(key):
            name = (cache.get(str(item_id)) or {}).get("name") or f"Item {item_id}"
            word = "below" if op == "<" else "above"
            toast("WoW price alert", f"{name} is {money(price)} ({word} {money(target)})")
            fired += 1
    state_file.write_text(json.dumps(new_state), encoding="utf-8")
    print(f"  price alerts: {len(alerts)} watched, {fired} new notification(s)")
