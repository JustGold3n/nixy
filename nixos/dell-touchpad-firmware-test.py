import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(sys.argv.pop(1)).resolve()
VERSION = "2023.12.13.946"


class TouchpadFirmwareTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.state = self.root / "state"
        self.state.mkdir()
        self.receipt = self.state / "installed-version"
        self.sysfs = self.root / "sys"
        self.model = self.sysfs / "class/dmi/id/product_name"
        self.model.parent.mkdir(parents=True)
        self.model.write_text("XPS 9320\n")
        self.ac = self.sysfs / "class/power_supply/AC/online"
        self.ac.parent.mkdir(parents=True)
        self.ac.write_text("1\n")
        self.calls = self.root / "calls"
        self.updater = self.root / "updater"
        self.updater.write_text(
            f"#!{sys.executable}\n"
            "import os, pathlib, sys\n"
            "with open(os.environ['CALLS'], 'a') as calls:\n"
            "    calls.write(sys.argv[1] + '\\n')\n"
            "if sys.argv[1] == '/l':\n"
            "    print(os.environ.get('DEVICES', 'Device #1 type: HID, path: /dev/hidraw1'))\n"
            "    if os.environ.get('UNPLUG'):\n"
            "        pathlib.Path(os.environ['AC']).write_text('0\\n')\n"
            "    sys.exit(int(os.environ.get('LIST_STATUS', '0')))\n"
            "print(os.environ.get('RESULT', 'Firmware update succeeded'))\n"
            "sys.exit(int(os.environ.get('UPDATE_STATUS', '0')))\n"
        )
        self.updater.chmod(0o755)

    def run_update(self, **environment):
        return subprocess.run(
            ["bash", str(SCRIPT), str(self.updater), VERSION,
             str(self.state), str(self.sysfs)],
            env={**os.environ, "CALLS": str(self.calls), "AC": str(self.ac),
                 **environment},
            capture_output=True,
            text=True,
        )

    def commands(self):
        return self.calls.read_text().splitlines() if self.calls.exists() else []

    def test_success_is_recorded_and_not_repeated(self):
        self.assertEqual(self.run_update().returncode, 0)
        self.assertEqual(self.receipt.read_text(), VERSION + "\n")
        self.assertEqual(self.commands(), ["/l", "/y"])
        self.assertEqual(self.run_update().returncode, 0)
        self.assertEqual(self.commands(), ["/l", "/y"])

    def test_known_newer_firmware_is_not_downgraded(self):
        self.receipt.write_text("2025.1.1.1000\n")
        self.assertEqual(self.run_update().returncode, 0)
        self.assertEqual(self.commands(), [])
        self.assertEqual(self.receipt.read_text(), "2025.1.1.1000\n")

    def test_older_receipt_allows_the_new_release(self):
        self.receipt.write_text("2023.4.3.423\n")
        self.assertEqual(self.run_update().returncode, 0)
        self.assertEqual(self.commands(), ["/l", "/y"])
        self.assertEqual(self.receipt.read_text(), VERSION + "\n")

    def test_wrong_model_and_battery_power_do_not_flash(self):
        self.model.write_text("Another laptop\n")
        self.assertEqual(self.run_update().returncode, 0)
        self.model.write_text("XPS 9320\n")
        self.ac.write_text("0\n")
        self.assertEqual(self.run_update().returncode, 0)
        self.ac.unlink()
        self.assertEqual(self.run_update().returncode, 0)
        self.assertEqual(self.commands(), [])
        self.assertFalse(self.receipt.exists())

    def test_unplugging_during_discovery_defers_the_update(self):
        self.assertEqual(self.run_update(UNPLUG="1").returncode, 0)
        self.assertEqual(self.commands(), ["/l"])
        self.assertFalse(self.receipt.exists())

    def test_missing_ambiguous_or_failed_discovery_never_flashes(self):
        for environment in (
            {"DEVICES": "No Aito devices were detected"},
            {"DEVICES": "Device #1 type: HID, path: /dev/hidraw1\n"
                        "Device #2 type: HID, path: /dev/hidraw2"},
            {"DEVICES": "Device #1 type: FT260, path: /dev/hidraw2"},
            {"DEVICES": "Device #1 type: FT260, path: /dev/hidraw2\n"
                        "Device #2 type: HID, path: /dev/hidraw1"},
            {"LIST_STATUS": "1"},
        ):
            with self.subTest(environment=environment):
                self.calls.unlink(missing_ok=True)
                self.assertNotEqual(self.run_update(**environment).returncode, 0)
                self.assertEqual(self.commands(), ["/l"])
                self.assertFalse(self.receipt.exists())

    def test_failed_or_unconfirmed_update_can_be_retried(self):
        for environment in (
            {"UPDATE_STATUS": "1"},
            {"RESULT": "Firmware update failed"},
            {"RESULT": "No Aito devices were detected"},
            {"RESULT": "Firmware update succeeded\nFirmware update failed"},
        ):
            with self.subTest(environment=environment):
                self.assertNotEqual(self.run_update(**environment).returncode, 0)
                self.assertFalse(self.receipt.exists())
        self.assertEqual(self.run_update().returncode, 0)
        self.assertEqual(self.receipt.read_text(), VERSION + "\n")

    def test_invalid_receipt_fails_without_flashing(self):
        self.receipt.write_text("incomplete\n")
        self.assertNotEqual(self.run_update().returncode, 0)
        self.assertEqual(self.commands(), [])


if __name__ == "__main__":
    unittest.main()
