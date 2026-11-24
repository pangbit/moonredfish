#!/usr/bin/env python3
"""Compare ordinary Port link reads over synthetic GET-only loopback."""
import argparse
import subprocess
import tempfile
from pathlib import Path

from test_gofish import ENV, REPO, ROOT, fixture, run_adapter

MANIFEST = ROOT + "/TypedCollectionTests"
PORTS = ROOT + "/Chassis/Synthetic/NetworkAdapters/1/Ports"
INTERFACES = ROOT + "/Systems/Synthetic/EthernetInterfaces"
FIRST = INTERFACES + "/1"
SECOND = INTERFACES + "/2"
UNAVAILABLE = INTERFACES + "/unavailable"
CASES = (
    ("complete", PORTS + "/complete", (SECOND, FIRST)),
    ("partial", PORTS + "/partial", (SECOND, UNAVAILABLE, FIRST)),
)


def make_fixture():
    routes = {
        ROOT + "/": {"Id": "RootService"},
        FIRST: {"@odata.id": FIRST, "Id": "eth-a", "SpeedMbps": 2500, "MTUSize": 1500},
        SECOND: {"@odata.id": SECOND, "Id": "eth-b", "SpeedMbps": 10000, "MTUSize": 9000},
        UNAVAILABLE: (404, {}),
        MANIFEST: {"Cases": [
            {"ID": ident, "URI": port, "Kind": "port-ethernet-links"}
            for ident, port, _ in CASES
        ]},
    }
    for ident, port, paths in CASES:
        routes[port] = {
            "@odata.id": port,
            "Id": ident,
            "Links": {"EthernetInterfaces": [{"@odata.id": path} for path in paths]},
        }
    items = [
        {"uri": SECOND, "id": "eth-b", "speed_mbps": 10000, "mtu_bytes": 9000},
        {"uri": FIRST, "id": "eth-a", "speed_mbps": 2500, "mtu_bytes": 1500},
    ]
    expected = {"cases": {
        "complete": {"items": items, "failures": {}},
        "partial": {"items": items, "failures": {UNAVAILABLE: 404}},
    }}
    return routes, expected


def build_adapters(workspace, moonbit_only):
    build = workspace / "moon"
    subprocess.run(
        ["moon", "build", "--frozen", "--target", "native", "--release", "--deny-warn",
         "-j", "2", "--target-dir", str(build), "examples/compare"],
        cwd=REPO, env=ENV, check=True, timeout=180,
    )
    native = build / "native/release/build/examples/compare/compare.exe"
    if not native.is_file():
        raise RuntimeError("MoonRedfish comparison executable is missing.")
    adapters = {"moonredfish": [str(native)]}
    if not moonbit_only:
        gofish = workspace / "gofish-compare"
        subprocess.run(
            ["go", "build", "-p", "2", "-mod=readonly", "-o", str(gofish), "."],
            cwd=REPO / "tools/gofish",
            env={**ENV, "GOPROXY": "off", "GOSUMDB": "off", "GOTOOLCHAIN": "local",
                 "GOTELEMETRY": "off", "GOWORK": "off"},
            check=True, timeout=180,
        )
        adapters["GoFish v0.27.0"] = [str(gofish)]
    return adapters


def verify_requests(client, state):
    concurrent = client == "GoFish v0.27.0"
    startup = [["GET", MANIFEST]]
    if concurrent:
        startup.insert(0, ["GET", ROOT + "/"])
    requests = state["requests"]
    offset = len(startup)
    assert requests[:offset] == startup, f"{client}: startup GETs differ"
    for ident, port, interfaces in CASES:
        assert requests[offset:offset + 1] == [["GET", port]], f"{client}: {ident}: Port GET differs"
        start = offset + 1
        offset = start + len(interfaces)
        observed = requests[start:offset]
        expected = [["GET", path] for path in interfaces]
        # GoFish waits for concurrent member reads before loading the next port.
        if concurrent:
            observed, expected = sorted(observed), sorted(expected)
        assert observed == expected, f"{client}: {ident}: interface GETs differ"
    assert offset == len(requests), f"{client}: extra GETs after the Port cases"
    assert not state["unexpected"], f"{client}: unexpected fixture request"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-only", action="store_true", help="compile adapters without starting HTTP")
    parser.add_argument("--moonbit-only", action="store_true", help="omit the cached GoFish reference")
    args = parser.parse_args()
    routes, expected = make_fixture()
    with tempfile.TemporaryDirectory(prefix="moonredfish-port-links-") as tmp:
        adapters = build_adapters(Path(tmp), args.moonbit_only)
        if args.build_only:
            print("Synthetic fixture prepared and comparison adapters compiled. HTTP was not run.")
            return
        for name, command in adapters.items():
            with fixture(routes) as (endpoint, state):
                result = run_adapter(name, command, "typed-collection", endpoint)
                assert result == expected, f"{name}: Port link results differ"
                verify_requests(name, state)
            print(f"{name}: complete and partial Port link reads passed")


if __name__ == "__main__":
    main()
