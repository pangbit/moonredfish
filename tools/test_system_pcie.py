#!/usr/bin/env python3
"""Check the two ComputerSystem PCIe arrays with synthetic loopback GETs."""
import tempfile
from pathlib import Path

from test_chassis_network_adapters import check
from test_gofish import ROOT
from test_parity import MISSING, NULL, error, ok, value
from test_pcie import PREFIX, project
from test_port_ethernet_links import build_adapters

SYSTEM = ROOT + "/Systems/Synthetic"
CHASSIS = ROOT + "/Chassis/Inventory"
DEVICES = CHASSIS + "/PCIeDevices"
FUNCTIONS = DEVICES + "/card/PCIeFunctions"
EMPTY = {"items": None, "failures": {}}


def links(*uris):
    return [{"@odata.id": uri} for uri in uris]


def check_family(name, command, key, base, other_key, other_base, kind):
    first, last, gone, absent = (base + "/" + ident for ident in ("b", "a", "gone", "absent"))
    peer = other_base + "/peer"
    other_links = {other_key: links(peer), "Links": {"Chassis": links(CHASSIS)}}
    resources = {
        first: {"@odata.id": first, "Id": "b"}, last: {"@odata.id": last, "Id": "a"},
        gone: (404, {}), absent: (404, {}),
        peer: {"@odata.id": peer, "Id": "peer"},
        CHASSIS: {"@odata.id": CHASSIS, "Id": "Inventory", "PCIeDevices": {"@odata.id": DEVICES}},
        DEVICES: {"Members": []},
    }
    partial = [first, gone, last, absent]
    duplicate = [first, last, first]
    cases = [
        ({**other_links, key: links(*partial)}, partial,
         {"items": [first, last], "failures": {gone: 404, absent: 404}}),
        ({key: links(*duplicate)}, duplicate, {"items": duplicate, "failures": {}}),
        ({key: links(absent, gone)}, [absent, gone], {"items": None, "failures": {absent: 404, gone: 404}}),
        ({}, [], EMPTY),
        ({key: None}, [], EMPTY),
        (other_links, [], EMPTY),
        ({**other_links, key: []}, [], EMPTY),
    ]
    plural = kind + "s"
    for owner, reads, expected in cases:
        check(name, command, "system-pcie-" + plural, owner, resources, expected, [], reads,
              owner_uri=SYSTEM)
    print(f"{name}: {len(cases)} {key} array cases passed")

    if name == "moonredfish":
        strict_items = [project(resources[uri], kind, name) for uri in (first, last)]
        strict = [
            ({**other_links, key: links(*partial)}, [first, gone], error("http")),
            ({**other_links, key: links(*duplicate)}, [first, last], ok(value(strict_items))),
            (other_links, [], ok(MISSING)),
            ({key: None}, [], ok(NULL)),
            ({**other_links, key: []}, [], ok(value([]))),
        ]
        for owner, reads, expected in strict:
            check(name, command, "system_" + plural, owner, resources, expected, [], reads,
                  mode="pcie", manifest=PREFIX, owner_uri=SYSTEM)
        print(f"{name}: {len(strict)} strict {key} cases passed")


def check_cases(name, command):
    check_family(name, command, "PCIeDevices", DEVICES, "PCIeFunctions", FUNCTIONS, "device")
    check_family(name, command, "PCIeFunctions", FUNCTIONS, "PCIeDevices", DEVICES, "function")


def main():
    with tempfile.TemporaryDirectory(prefix="moonredfish-system-pcie-") as tmp:
        for name, command in build_adapters(Path(tmp), moonbit_only=False).items():
            check_cases(name, command)


if __name__ == "__main__":
    main()
