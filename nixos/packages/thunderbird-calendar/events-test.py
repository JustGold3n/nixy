import datetime as dt
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest
from zoneinfo import ZoneInfo

import events


class CalendarTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.home = Path(self.temporary.name)
        self.profile = self.home / ".thunderbird/default"
        (self.profile / "calendar-data").mkdir(parents=True)
        (self.profile.parent / "profiles.ini").write_text(
            "[Profile0]\nPath=default\nIsRelative=1\nDefault=1\n"
        )
        self.prefs = {
            "calendar.registry.google.uri": "https://apidata.googleusercontent.com/caldav/v2/example/events",
            "calendar.registry.google.type": "caldav",
            "calendar.registry.google.name": "Work",
            "calendar.registry.other.uri": "https://example.org/calendar",
            "calendar.registry.other.type": "caldav",
        }
        self.save_preferences()
        self.database = self.profile / "calendar-data/cache.sqlite"
        with sqlite3.connect(self.database) as db:
            db.execute("CREATE TABLE cal_events (cal_id TEXT, id TEXT, title TEXT, flags INTEGER, event_start INTEGER, event_end INTEGER, event_start_tz TEXT, event_end_tz TEXT, recurrence_id INTEGER, recurrence_id_tz TEXT, ical_status TEXT, offline_journal INTEGER)")
            db.execute("CREATE TABLE cal_recurrence (cal_id TEXT, item_id TEXT, icalString TEXT)")
        self.timezone = ZoneInfo("Europe/Prague")

    def save_preferences(self):
        (self.profile / "prefs.js").write_text("".join(
            f"user_pref({json.dumps(key)}, {json.dumps(value)});\n"
            for key, value in self.prefs.items()
        ))

    def add_event(self, uid, start, end, *, calendar="google", flags=0,
                  timezone="UTC", recurrence=None, status="CONFIRMED", offline=None):
        def stamp(value):
            if value is None:
                return None
            parsed = dt.datetime.fromisoformat(value).replace(tzinfo=dt.timezone.utc)
            return int(parsed.timestamp() * 1_000_000)
        with sqlite3.connect(self.database) as db:
            db.execute("INSERT INTO cal_events VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", (
                calendar, uid, uid, flags, stamp(start), stamp(end), timezone, timezone,
                stamp(recurrence), timezone, status, offline,
            ))

    def read(self, start, end):
        return events.read_events(self.home, dt.date.fromisoformat(start), dt.date.fromisoformat(end), self.timezone)

    def test_cache_configuration_preserves_preferences_and_is_idempotent(self):
        path = self.profile / "user.js"
        original = 'user_pref("custom.setting", "kept");\n'
        path.write_text(original)
        events.enable_cache(self.profile)
        first = path.read_text()
        events.enable_cache(self.profile)
        self.assertEqual(first, path.read_text())
        self.assertTrue(first.startswith(original))
        self.assertIn('calendar.registry.google.cache.enabled", true', first)
        self.assertNotIn('calendar.registry.other.cache.enabled', first)
        self.assertEqual(path.stat().st_mode & 0o777, 0o600)

    def test_only_visible_enabled_google_calendars_are_imported(self):
        self.add_event("private", "2026-11-19T08:00", "2026-11-19T09:00")
        self.add_event("other", "2026-11-19T08:00", "2026-11-19T09:00", calendar="other")
        self.assertEqual([item["title"] for item in self.read("2026-11-19", "2026-11-20")], ["private"])
        self.prefs["calendar.registry.google.disabled"] = True
        self.save_preferences()
        with self.assertRaisesRegex(ValueError, "Connect Google Calendar"):
            self.read("2026-11-19", "2026-11-20")

    def test_recurrence_exclusions_and_rescheduled_instances_cross_dst(self):
        self.add_event("meeting", "2026-10-23T07:00", "2026-10-23T08:00", timezone="Europe/Prague")
        self.add_event("meeting", "2026-10-24T09:00", "2026-10-24T10:00", timezone="Europe/Prague", recurrence="2026-10-24T07:00")
        with sqlite3.connect(self.database) as db:
            db.execute("INSERT INTO cal_recurrence VALUES ('google', 'meeting', ?)", (
                "RRULE:FREQ=DAILY;COUNT=4\r\nEXDATE;TZID=Europe/Prague:20261026T090000",))
        result = self.read("2026-10-23", "2026-10-27")
        self.assertEqual([item["time"] for item in result], ["09:00", "11:00", "09:00"])

    def test_all_day_and_midnight_ends_are_exclusive(self):
        self.add_event("holiday", "2026-11-18", "2026-11-20", flags=8, timezone="floating")
        self.add_event("late", "2026-11-19T22:00", "2026-11-19T23:00")
        result = self.read("2026-11-19", "2026-11-21")
        last_day = (dt.date(2026, 11, 20) - events.EPOCH).days
        self.assertEqual(len(result), 2)
        self.assertTrue(all(item["end"] == last_day for item in result))
        self.assertEqual(result[0]["time"], "All day")

    def test_cancelled_and_offline_deleted_events_are_hidden(self):
        self.add_event("cancelled", "2026-11-19T08:00", "2026-11-19T09:00", status="CANCELLED")
        self.add_event("deleted", "2026-11-19T08:00", "2026-11-19T09:00", offline=4)
        self.assertEqual(self.read("2026-11-19", "2026-11-20"), [])

    def test_missing_cache_is_distinct_from_an_empty_day(self):
        self.assertEqual(self.read("2026-11-19", "2026-11-20"), [])
        self.database.unlink()
        with self.assertRaisesRegex(ValueError, "finish syncing"):
            self.read("2026-11-19", "2026-11-20")

    def test_live_snapshot_reads_committed_wal_without_touching_the_source(self):
        with sqlite3.connect(self.database) as source:
            source.execute("PRAGMA locking_mode=EXCLUSIVE")
            source.execute("PRAGMA journal_mode=WAL")
            source.execute("CREATE TABLE snapshot_check (value TEXT)")
            source.execute("INSERT INTO snapshot_check VALUES ('committed')")
            source.commit()
            source.execute("INSERT INTO snapshot_check VALUES ('uncommitted')")
            with events.calendar_database(self.database) as snapshot:
                self.assertEqual(snapshot.execute("SELECT value FROM snapshot_check").fetchall(), [("committed",)])
            self.assertEqual(source.execute("SELECT count(*) FROM snapshot_check").fetchone()[0], 2)


if __name__ == "__main__":
    unittest.main()
