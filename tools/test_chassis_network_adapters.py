#!/usr/bin/env python3
"""Compare Chassis.NetworkAdapters reads with synthetic GETs on loopback."""
import tempfile
from pathlib import Path

from test_gofish import ROOT, fixture, run_adapter
from test_port_ethernet_links import MANIFEST, build_adapters

CHASSIS = ROOT + "/Chassis/Synthetic"
COLLECTION = ROOT + "/Chassis/Inventory/NetworkAdapters"
FIRST = COLLECTION + "/b"
DOWN = COLLECTION + "/unavailable"
LAST = COLLECTION + "/a"


def check(name, command, kind, owner, resources, expected, pages, members, *,
          mode="typed-collection", manifest=MANIFEST, owner_uri=CHASSIS):
    routes = {
        ROOT + "/": {"Id": "RootService"},
        manifest: {"Cases": [{"ID": "inventory", "Kind": kind, "URI": owner_uri}]},
        owner_uri: {"@odata.id": owner_uri, "Id": "Synthetic", **owner},
        **resources,
    }
    with fixture(routes) as (endpoint, state):
        actual = run_adapter(name, command, mode, endpoint)
        assert actual == {"cases": {"inventory": expected}}, f"{name}: {kind}: {actual}"
        startup = [ROOT + "/"] if name == "GoFish v0.27.0" else []
        prefix = [["GET", p] for p in startup + [manifest, owner_uri] + pages]
        observed = state["requests"]
        assert observed[:len(prefix)] == prefix, f"{name}: collection GETs differ"
        tail = observed[len(prefix):]
        wanted = [["GET", path] for path in members]
        if name == "GoFish v0.27.0":
            # The reference resolves members concurrently and preserves their result order.
            tail, wanted = sorted(tail), sorted(wanted)
        assert tail == wanted and not state["unexpected"], f"{name}: member GETs differ"


def member_404(name, command, strict=False):
    members = [FIRST, DOWN, LAST]
    routes = {
        COLLECTION: {"Members": [{"@odata.id": member} for member in members]},
        FIRST: {"@odata.id": FIRST, "Id": "b"},
        DOWN: (404, {}),
        LAST: {"@odata.id": LAST, "Id": "a"},
    }
    owner = {"NetworkAdapters": {"@odata.id": COLLECTION}}
    if strict:
        check(name, command, "strict-chassis-adapters", owner, routes, {"status": 404},
              [COLLECTION], [FIRST, DOWN])
    else:
        check(name, command, "chassis-adapters", owner, routes,
              {"items": [FIRST, LAST], "failures": {DOWN: 404}}, [COLLECTION], members)


def page_404(name, command):
    next_page = COLLECTION + "?$skip=1"
    owner = {"NetworkAdapters": {"@odata.id": COLLECTION}}
    routes = {
        COLLECTION: {"Members": [{"@odata.id": FIRST, "Id": "b"}],
                     "Members@odata.nextLink": next_page},
        next_page: (404, {}),
    }
    check(name, command, "chassis-adapters", owner, routes,
          {"items": [FIRST], "failures": {COLLECTION: 404}}, [COLLECTION, next_page], [])


def main():
    with tempfile.TemporaryDirectory(prefix="moonredfish-chassis-adapters-") as tmp:
        for name, command in build_adapters(Path(tmp), moonbit_only=False).items():
            if name == "moonredfish":
                member_404(name, command, strict=True)
                print("moonredfish: strict reader stopped at the missing adapter")
            member_404(name, command)
            page_404(name, command)
            empty = {"items": None, "failures": {}}
            for owner in ({}, {"NetworkAdapters": None}):
                check(name, command, "chassis-adapters", owner, {}, empty, [], [])
            check(name, command, "chassis-adapters", {"NetworkAdapters": {"@odata.id": COLLECTION}},
                  {COLLECTION: {"Members": []}}, empty, [COLLECTION], [])
            print(f"{name}: member 404, continuation 404, missing, null and empty collection passed")


if __name__ == "__main__":
    main()
