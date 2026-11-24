#!/usr/bin/env python3
"""Check modern and legacy chassis PCIe inventory using synthetic loopback GETs."""
import tempfile
from pathlib import Path

from test_chassis_network_adapters import check
from test_gofish import ROOT
from test_pcie import PREFIX
from test_port_ethernet_links import build_adapters

PAGE = ROOT + "/Chassis/Inventory/PCIeDevices"
NEXT = PAGE + "?$skip=2"
B = PAGE + "/b"
GONE = PAGE + "/unavailable"
A = PAGE + "/a"
DECOY = PAGE + "/legacy-only"
MODERN = {"PCIeDevices": {"@odata.id": PAGE},
          "Links": {"PCIeDevices": [{"@odata.id": DECOY}]}}
LEGACY = {"Links": {"PCIeDevices": [{"@odata.id": uri} for uri in (B, GONE, A)]}}
B_BODY = {"@odata.id": B, "Id": "b", "DeviceType": "MultiFunction"}
A_BODY = {"@odata.id": A, "Id": "a", "DeviceType": "SingleFunction"}
MEMBERS = {B: B_BODY, GONE: (404, {}), A: A_BODY}
PARTIAL = {"items": [B, A], "failures": {GONE: 404}}


def check_cases(name, command):
    # A legacy link is also advertised to detect an unsolicited fallback on error.
    paged = {**MEMBERS, PAGE: {"Members": [B_BODY, {"@odata.id": GONE}],
                               "Members@odata.nextLink": NEXT},
             NEXT: {"Members": [{"@odata.id": A}]}}
    first_page = {"Members": [B_BODY], "Members@odata.nextLink": NEXT}
    cases = [
        (MODERN, paged, PARTIAL, [PAGE, NEXT], [GONE, A]),
        (LEGACY, MEMBERS, PARTIAL, [], [B, GONE, A]),
        ({"Links": {"PCIeDevices": [{"@odata.id": GONE}]}}, {GONE: (404, {})},
         {"items": None, "failures": {GONE: 404}}, [], [GONE]),
        (MODERN, {PAGE: first_page, NEXT: (404, {})},
         {"items": [B], "failures": {PAGE: 404}}, [PAGE, NEXT], []),
        (MODERN, {PAGE: (404, {})}, {"items": None, "failures": {PAGE: 404}}, [PAGE], []),
        (MODERN, {PAGE: {"Members": []}}, {"items": None, "failures": {}}, [PAGE], []),
        ({}, {}, {"items": [], "failures": {}}, [], []),
        ({"Links": {"PCIeDevices": []}}, {}, {"items": [], "failures": {}}, [], []),
    ]
    for owner, routes, expected, pages, members in cases:
        check(name, command, "chassis-pcie-devices", owner, routes, expected, pages, members)
    print(f"{name}: {len(cases)} chassis PCIe inventory cases passed")


def check_strict_reader(command):
    linked = [{"@odata.id": uri} for uri in (B, GONE, A)]
    for owner, routes, pages in [(MODERN, {**MEMBERS, PAGE: {"Members": linked}}, [PAGE]),
                                 (LEGACY, MEMBERS, [])]:
        check("moonredfish", command, "chassis_devices", owner, routes,
              {"ok": False, "error": "http", "value": None}, pages, [B, GONE],
              mode="pcie", manifest=PREFIX)
    print("moonredfish: strict collection and link-array readers stopped at the missing device")


def main():
    with tempfile.TemporaryDirectory(prefix="moonredfish-chassis-pcie-") as tmp:
        for name, command in build_adapters(Path(tmp), moonbit_only=False).items():
            check_cases(name, command)
            if name == "moonredfish":
                check_strict_reader(command)


if __name__ == "__main__":
    main()
