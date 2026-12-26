"""Read Google events from Thunderbird's offline cache without accessing credentials."""

import configparser
from contextlib import closing, contextmanager
import datetime as dt
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
import sys
import tempfile
from urllib.parse import urlsplit
from zoneinfo import ZoneInfo

import icalendar
import recurring_ical_events

EPOCH = dt.date(1970, 1, 1)
BEGIN = "// BEGIN suzuha Google calendar cache\n"
END = "// END suzuha Google calendar cache\n"


def profiles(home):
    root = home / ".thunderbird"
    config = configparser.ConfigParser(interpolation=None)
    config.read(root / "profiles.ini")
    entries = [config[s] for s in config.sections() if s.startswith("Profile")]
    defaults = [s for s in entries if s.get("Default") == "1"]
    return [
        root / s["Path"] if s.get("IsRelative", "1") == "1" else Path(s["Path"])
        for s in defaults or entries[:1]
    ]


def google_calendars(profile):
    prefs = {}
    for name in ("prefs.js", "user.js"):
        path = profile / name
        if not path.exists():
            continue
        for match in re.finditer(r'^user_pref\(("(?:[^"\\]|\\.)*"), (.+)\);$', path.read_text(), re.M):
            key, value = json.loads("[" + match[1] + "," + match[2] + "]")
            prefs[key] = value
    calendars = {}
    for key, value in prefs.items():
        if not key.startswith("calendar.registry.") or not key.endswith(".uri"):
            continue
        prefix = key[:-3]
        uri = urlsplit(value)
        google = uri.hostname == "apidata.googleusercontent.com" or (
            uri.hostname in {"www.googleapis.com", "www.google.com"}
            and uri.path.startswith(("/caldav/v2/", "/calendar/dav/"))
        )
        if (google and uri.scheme == "https" and prefs.get(prefix + "type") == "caldav"
                and not prefs.get(prefix + "disabled", False)
                and prefs.get(prefix + "calendar-main-in-composite", True)):
            calendars[prefix[len("calendar.registry."):-1]] = prefs.get(prefix + "name", "Google Calendar")
    return calendars


def enable_cache(profile):
    calendars = google_calendars(profile)
    if not calendars:
        return
    path = profile / "user.js"
    old = path.read_text() if path.exists() else ""
    body = re.sub(re.escape(BEGIN) + r".*?" + re.escape(END), "", old, flags=re.S)
    body = body.rstrip("\n") + "\n" if body else ""
    text = body + BEGIN + "".join(
        'user_pref(' + json.dumps(f"calendar.registry.{key}.cache.enabled") + ', true);\n'
        for key in sorted(calendars)
    ) + END
    if text == old:
        return
    # Thunderbird reads user.js at startup; preserve every preference outside our block.
    with tempfile.NamedTemporaryFile(mode="w", dir=profile, delete=False) as stream:
        temporary = Path(stream.name)
        try:
            stream.write(text)
            stream.flush()
            os.fsync(stream.fileno())
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)


def stored_date(value, timezone, all_day=False):
    stamp = dt.datetime.fromtimestamp(value / 1_000_000, dt.timezone.utc)
    if timezone in (None, "", "floating"):
        stamp = stamp.replace(tzinfo=None)
    elif timezone.startswith("BEGIN:VTIMEZONE"):
        stamp = stamp.astimezone(icalendar.Timezone.from_ical(timezone).to_tz())
    else:
        stamp = stamp.astimezone(ZoneInfo(timezone))
    return stamp.date() if all_day else stamp


@contextmanager
def calendar_database(database):
    # Thunderbird holds an exclusive SQLite lock. Copy a stable database/WAL pair;
    # SQLite recovers committed WAL frames in our private copy, never in the profile.
    files = [database, Path(str(database) + "-wal")]

    def signature(path):
        try:
            stat = path.stat()
            return stat.st_ino, stat.st_size, stat.st_mtime_ns, stat.st_ctime_ns
        except FileNotFoundError:
            return None

    with tempfile.TemporaryDirectory(prefix="suzuha-calendar-") as temporary:
        target = Path(temporary)
        for _ in range(3):
            before = [signature(path) for path in files]
            for path, present in zip(files, before):
                copy = target / path.name
                if present is None:
                    copy.unlink(missing_ok=True)
                else:
                    try:
                        shutil.copyfile(path, copy)
                    except FileNotFoundError:
                        break
            else:
                if before == [signature(path) for path in files]:
                    break
        else:
            raise OSError("Calendar changed during snapshot")
        with closing(sqlite3.connect(target / database.name)) as db:
            db.execute("PRAGMA query_only = ON")
            yield db


def cached_events(database, calendars, start, end, local_timezone):
    events = []
    with calendar_database(database) as db:
        db.row_factory = sqlite3.Row
        # One read transaction keeps masters, recurrence rules and exceptions consistent.
        db.execute("BEGIN")
        for calendar_id, name in calendars.items():
            calendar = icalendar.Calendar()
            rules = {}
            for row in db.execute("SELECT item_id, icalString FROM cal_recurrence WHERE cal_id = ?", (calendar_id,)):
                rules.setdefault(row["item_id"], []).append(row["icalString"])
            rows = list(db.execute("SELECT * FROM cal_events WHERE cal_id = ?", (calendar_id,)))
            deleted = {row["id"] for row in rows if row["offline_journal"] == 4 and row["recurrence_id"] is None}
            for row in rows:
                if row["id"] in deleted:
                    continue
                event = icalendar.Event()
                event.add("uid", row["id"])
                event.add("summary", row["title"] or "Untitled event")
                all_day = bool(row["flags"] & 8)
                event.add("dtstart", stored_date(row["event_start"], row["event_start_tz"], all_day))
                event.add("dtend", stored_date(row["event_end"], row["event_end_tz"], all_day))
                if row["ical_status"] or row["offline_journal"] == 4:
                    event.add("status", "CANCELLED" if row["offline_journal"] == 4 else row["ical_status"])
                if row["recurrence_id"] is not None:
                    event.add("recurrence-id", stored_date(row["recurrence_id"], row["recurrence_id_tz"], bool(row["flags"] & 512)))
                else:
                    for rule in rules.get(row["id"], []):
                        fragment = icalendar.Event.from_ical("BEGIN:VEVENT\r\n" + rule + "\r\nEND:VEVENT\r\n")
                        for key, value in fragment.property_items():
                            if key not in {"BEGIN", "END"}:
                                event.add(key, value, encode=False)
                calendar.add_component(event)
            lower = dt.datetime.combine(start, dt.time.min, local_timezone)
            upper = dt.datetime.combine(end, dt.time.min, local_timezone)
            for event in recurring_ical_events.of(calendar).between(lower, upper):
                if event.get("status") == "CANCELLED":
                    continue
                begin = event.decoded("dtstart")
                finish = event.decoded("dtend")
                all_day = not isinstance(begin, dt.datetime)
                if all_day:
                    first = begin
                    last = max(begin, finish - dt.timedelta(days=1))
                    time = "All day"
                else:
                    begin = begin.replace(tzinfo=local_timezone) if begin.tzinfo is None else begin.astimezone(local_timezone)
                    finish = finish.replace(tzinfo=local_timezone) if finish.tzinfo is None else finish.astimezone(local_timezone)
                    first = begin.date()
                    last = max(begin, finish - dt.timedelta(microseconds=1)).date()
                    time = begin.strftime("%H:%M")
                events.append({
                    "start": (first - EPOCH).days,
                    "end": (last - EPOCH).days + 1,
                    "time": time,
                    "title": " ".join(str(event.get("summary", "Untitled event")).split())[:200],
                    "calendar": " ".join(name.split())[:100],
                })
    return events


def read_events(home, start, end, local_timezone):
    found = False
    events = []
    for profile in profiles(home):
        calendars = google_calendars(profile)
        if not calendars:
            continue
        found = True
        database = profile / "calendar-data/cache.sqlite"
        if not database.exists():
            raise ValueError("Open Thunderbird to finish syncing Google Calendar.")
        events.extend(cached_events(database, calendars, start, end, local_timezone))
    if not found:
        raise ValueError("Connect Google Calendar in Thunderbird first.")
    return sorted(events, key=lambda event: (event["start"], event["time"] != "All day", event["time"], event["title"]))


def main():
    try:
        home = Path.home()
        if sys.argv[1:] == ["--enable-cache"]:
            for profile in profiles(home):
                enable_cache(profile)
            return 0
        start, end = (EPOCH + dt.timedelta(days=int(arg)) for arg in sys.argv[1:])
        if not 0 < (end - start).days <= 62:
            raise ValueError("Invalid calendar range.")
        with open("/etc/localtime", "rb") as stream:
            timezone = ZoneInfo.from_file(stream)
        events = read_events(home, start, end, timezone)
        for event in events:
            print(event["start"], event["end"], event["time"], event["title"], event["calendar"], sep="\t")
        return 0
    except (OSError, sqlite3.Error, ValueError, KeyError, OverflowError) as error:
        message = str(error) if isinstance(error, ValueError) else "Could not read the calendar. Open Thunderbird and retry."
        print(message)
        return 1


if __name__ == "__main__":
    sys.exit(main())
