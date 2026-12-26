"""Exercise the local exceptions with vulnix's real filtering and exit codes."""

import contextlib
import io
import sys

from vulnix.derivation import Derive
from vulnix.output import output
from vulnix.vulnerability import Vulnerability
from vulnix.whitelist import Whitelist


with open(sys.argv[1], encoding="utf-8") as source:
    whitelist = Whitelist.load(source)


def filter_cves(name, cves):
    return whitelist.find(Derive(name=name), {Vulnerability(cve) for cve in cves})


def exit_code(items):
    with contextlib.redirect_stdout(io.StringIO()):
        return output(items)


cases = {
    "shellcheck-0.11.0": {"CVE-2021-28794"},
    "snappy-1.2.2": {"CVE-2023-28115", "CVE-2023-41330"},
    "vhs-0.11.0": {"CVE-2021-28381"},
    "vhs-0.11.0-fish-completions": {"CVE-2021-28381"},
    "zlib-1.3.2": {"CVE-2026-27820", "CVE-2023-6992"},
    "zlib-1.4": {"CVE-2026-27820", "CVE-2023-6992"},
}
for name, cves in cases.items():
    item = filter_cves(name, cves)
    assert {v.cve_id for v in item.masked} == cves, name
    assert exit_code([item]) == 0, name

    # A new advisory for the same package must still fail the audit.
    item = filter_cves(name, cves | {"CVE-2099-99999"})
    assert {v.cve_id for v in item.report} == {"CVE-2099-99999"}, name
    assert exit_code([item]) == 2, name

for name, cves in {
    "sqlite-3.53.3": {"CVE-2026-119373"},
    "sqlite-3.54.0": {"CVE-2026-119586"},
    "taglib-1.13.1": {"CVE-2023-47466"},
    "unrelated-1.0": set().union(*cases.values()),
}.items():
    item = filter_cves(name, cves)
    assert {v.cve_id for v in item.report} == cves, name
    assert exit_code([item]) == 2, name

assert all(rule.pname != "*" and rule.cve for rule in whitelist.entries.values())
print("vulnix exceptions: verified false positives filtered; other findings still fail")
