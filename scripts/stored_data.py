"""Reads what the app has stored, for install.sh. Never writes anything.

Gets the preferences of the app, as a property list.

python3 -I stored_data.py any
    prints whether there are records, "yes" or "no"
python3 -I stored_data.py running <start of the app>
    prints how many focus sessions are running
python3 -I stored_data.py compare <backup> <Application Support>
    fails if anything in the backup is missing or changed
"""
import json
import plistlib
import sys
import time
from datetime import datetime, timedelta
from pathlib import Path

stored = plistlib.loads(sys.stdin.buffer.read())
now = datetime.now()


def rows(data, key):
    return json.loads(data.get("flutter." + key, "[]"))


def when(milliseconds):
    return datetime.fromtimestamp(milliseconds / 1000)


if sys.argv[1] == "any":
    # What macOS itself stores for the app does not count. The mark does: with
    # it the app has moved the old data or decided not to, see DataMove.swift.
    print("yes" if any(k.startswith("flutter.") or k == "brainrot_data_move" for k in stored) else "no")
    sys.exit()

if sys.argv[1] == "running":
    # A session that was running when the app was last quit stays "active" for
    # good, so only those begun since the app started count.
    start = datetime.fromtimestamp(time.mktime(time.strptime(sys.argv[2].strip())))
    print(sum(s["state"] in ("active", "paused") and when(s["startTime"]) >= start
              for s in rows(stored, "focus_sessions")))
    sys.exit()


# The app itself drops records after 30 days, and plans half an hour after their time.
def dropped(key, row):
    if key == "app_usage_data":
        return when(row["date"]) <= now - timedelta(days=30)
    return row.get("state") == "planned" and when(row["startTime"]) <= now - timedelta(minutes=30)


def is_day(name):
    try:
        datetime.strptime(name, "%Y-%m-%d")
        return True
    except ValueError:
        return False


# Whether a day is over and still kept, so that nothing may change in it.
def settled(day):
    return now - timedelta(days=30) < datetime.strptime(day, "%Y-%m-%d") and day != f"{now:%Y-%m-%d}"


backup, support = Path(sys.argv[2]), Path(sys.argv[3])
before = plistlib.loads((backup / "data.plist").read_bytes())
lost = 0

for key in ("app_usage_data", "focus_sessions", "health_scores_data", "mindful_rules"):
    old = rows(before, key)
    new = rows(stored, key)
    kept = {json.dumps(row, sort_keys=True) for row in new}
    # The last score is that of today and goes on changing.
    checked = old[:-1] if key == "health_scores_data" else [row for row in old if not dropped(key, row)]
    missing = sum(json.dumps(row, sort_keys=True) not in kept for row in checked)
    print(f"{key}: {len(old)} before, {len(new)} now, {missing} missing or changed")
    lost += missing

for key in sorted(k for k in before if k.startswith("flutter.")):
    day = key.partition("flutter.input_activity_")[2]
    # Of the other keys only the presence counts: they change while the app runs.
    gone = settled(day) and stored.get(key) != before[key] if is_day(day) else key not in stored
    if gone:
        print("missing or changed:", key)
        lost += 1

for file in sorted((backup / "Application Support/background_apps").glob("*.json")):
    current = support / "background_apps" / file.name
    # The temperatures of a day are kept in <date>.heat.json, as long as the day itself.
    day = file.stem[:-len(".heat")] if file.stem.endswith(".heat") else file.stem
    same = current.exists() and current.read_bytes() == file.read_bytes()
    # The app leaves a file without a day in its name alone, so that one has to be there.
    gone = settled(day) and not same if is_day(day) else not current.exists()
    if gone:
        print("missing or changed:", current)
        lost += 1

sys.exit(lost > 0)
