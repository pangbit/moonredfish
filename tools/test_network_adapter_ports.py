#!/usr/bin/env python3
"""Check NetworkAdapter.Ports discovery and partial results on synthetic loopback."""
import tempfile
from pathlib import Path

from test_gofish import ROOT, fixture, run_adapter
from test_port_ethernet_links import MANIFEST, build_adapters

ADAPTER = ROOT + "/Chassis/Synthetic/NetworkAdapters/slot-2"
PORTS = ROOT + "/Chassis/Synthetic/NetworkAdapters/by-id/Ports"
NEXT = PORTS + "?$skip=1"
A, B = PORTS + "/a", PORTS + "/b"
MISSING = PORTS + "/unavailable"
INLINE = {"@odata.id": B, "Id": "b", "LinkStatus": "LinkDown", "CurrentSpeedGbps": 0}
LINKED = {"@odata.id": A, "Id": "a", "LinkStatus": "LinkUp", "CurrentSpeedGbps": 2.5}
B_RESULT = {"uri": B, "id": "b", "link_status": "LinkDown", "speed_gbps": 0}
A_RESULT = {"uri": A, "id": "a", "link_status": "LinkUp", "speed_gbps": 2.5}


def check(name, command, case, owner_fields, routes, reads, items, failures):
    routes = {
        **routes,
        ROOT + "/": {"Id": "RootService"},
        MANIFEST: {"Cases": [{"ID": case, "Kind": "adapter-ports", "URI": ADAPTER}]},
        ADAPTER: {"@odata.id": ADAPTER, "Id": "slot-2", **owner_fields},
    }
    expected_items = {"state": "value", "value": items} if items else {"state": "nil"}
    expected = {"cases": {case: {
        "ok": not failures, "error": "collection" if failures else "",
        "value": {"items": expected_items, "failures": failures},
    }}}
    with fixture(routes) as (endpoint, state):
        result = run_adapter(name, command, "typed-collection", endpoint)
        assert result == expected, f"{name}: {case}: {result} != {expected}"
        startup = [ROOT + "/"] if name == "GoFish v0.27.0" else []
        paths = startup + [MANIFEST, ADAPTER] + reads
        assert state["requests"] == [["GET", uri] for uri in paths], f"{name}: {case}: GETs differ"
        assert not state["unexpected"], f"{name}: {case}: unexpected request"


def check_chassis_path(name, command):
    chassis = ROOT + "/Chassis/Synthetic"
    adapters = chassis + "/NetworkAdapters"
    iface = ROOT + "/Systems/Synthetic/EthernetInterfaces/onboard"
    routes = {
        ROOT + "/": {"Id": "RootService"},
        MANIFEST: {"Cases": [{"ID": "path", "Kind": "chassis-network-paths", "URI": chassis}]},
        chassis: {"@odata.id": chassis, "Id": "Synthetic", "NetworkAdapters": {"@odata.id": adapters}},
        adapters: {"Members": [{"@odata.id": ADAPTER}]},
        ADAPTER: {"@odata.id": ADAPTER, "Id": "slot-2", "Ports": {"@odata.id": PORTS}},
        PORTS: {"Members": [{"@odata.id": A}]},
        A: {**LINKED, "Links": {"EthernetInterfaces": [{"@odata.id": iface}]}},
        iface: {"@odata.id": iface, "Id": "onboard"},
    }
    with fixture(routes) as (endpoint, state):
        result = run_adapter(name, command, "typed-collection", endpoint)
        assert result == {"cases": {"path": [[ADAPTER, A, iface]]}}, f"{name}: wrong chassis path"
        startup = [ROOT + "/"] if name == "GoFish v0.27.0" else []
        reads = startup + [MANIFEST, chassis, adapters, ADAPTER, PORTS, A, iface]
        assert state["requests"] == [["GET", uri] for uri in reads], f"{name}: chassis GETs differ"
        assert not state["unexpected"], f"{name}: unexpected chassis request"


def main():
    advertised = {"Ports": {"@odata.id": PORTS}}
    first_page = {"Members": [INLINE], "Members@odata.nextLink": NEXT}
    cases = [
        ("paged", advertised, {
            PORTS: first_page, NEXT: {"Members": [{"@odata.id": A}]}, A: LINKED,
        }, [PORTS, NEXT, A], [B_RESULT, A_RESULT], {}),
        ("member-404", advertised, {
            PORTS: {"Members": [{"@odata.id": MISSING}, INLINE]}, MISSING: (404, {}),
        }, [PORTS, MISSING], [B_RESULT], {MISSING: "http"}),
        ("page-404", advertised, {
            PORTS: first_page, NEXT: (404, {}),
        }, [PORTS, NEXT], [B_RESULT], {PORTS: "http"}),
        ("empty", advertised, {PORTS: {"Members": []}}, [PORTS], [], {}),
        ("null", {"Ports": None}, {}, [], [], {}),
        ("legacy-only", {"NetworkPorts": {"@odata.id": ADAPTER + "/NetworkPorts"}}, {}, [], [], {}),
    ]
    with tempfile.TemporaryDirectory(prefix="moonredfish-adapter-ports-") as tmp:
        for name, command in build_adapters(Path(tmp), moonbit_only=False).items():
            for case in cases:
                check(name, command, *case)
            print(f"{name}: {len(cases)} NetworkAdapter.Ports cases passed")
            check_chassis_path(name, command)
            print(f"{name}: chassis to Ethernet interface path passed")


if __name__ == "__main__":
    main()
