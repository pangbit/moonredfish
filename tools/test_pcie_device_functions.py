#!/usr/bin/env python3
"""Check PCIe function source selection, partial reads and strict reads on loopback."""
import tempfile
from pathlib import Path

from test_chassis_network_adapters import check
from test_gofish import ROOT
from test_parity import MISSING, NULL, error, ok, value
from test_pcie import PREFIX, project
from test_port_ethernet_links import build_adapters

DEVICE = ROOT + "/Chassis/Synthetic/PCIeDevices/card"
PAGE = DEVICE + "/PCIeFunctions"
NEXT = PAGE + "?$skip=2"
B, GONE, A = (PAGE + "/" + ident for ident in ("b", "unavailable", "a"))
OLD = ROOT + "/Systems/Synthetic/PCIeFunctions/old"


def links(*uris):
    return [{"@odata.id": uri} for uri in uris]


def legacy(*uris):
    return {"Links": {"PCIeFunctions": links(*uris)}}


MODERN = {"PCIeFunctions": {"@odata.id": PAGE}}
BOTH = {**MODERN, **legacy(OLD)}
B_BODY = {"@odata.id": B, "Id": "b", "FunctionId": 2}
A_BODY = {"@odata.id": A, "Id": "a", "FunctionId": 1}
OLD_BODY = {"@odata.id": OLD, "Id": "old", "FunctionId": 3}
MEMBERS = {B: B_BODY, GONE: (404, {}), A: A_BODY}
PAGED = {**MEMBERS, PAGE: {"Members": [B_BODY, *links(GONE)], "Members@odata.nextLink": NEXT},
         NEXT: {"Members": links(A)}}
PARTIAL = {"items": [B, A], "failures": {GONE: 404}}
EMPTY = {"items": None, "failures": {}}


def check_cases(name, command):
    cases = [
        (MODERN, PAGED, PARTIAL, [PAGE, NEXT], [GONE, A]),
        (legacy(B, GONE, A), MEMBERS, PARTIAL, [], [B, GONE, A]),
        ({**MODERN, **legacy()}, PAGED, PARTIAL, [PAGE, NEXT], [GONE, A]),
        (legacy(GONE), MEMBERS, {"items": None, "failures": {GONE: 404}}, [], [GONE]),
        (MODERN, {PAGE: {"Members": [B_BODY], "Members@odata.nextLink": NEXT}, NEXT: (404, {})},
         {"items": [B], "failures": {PAGE: 404}}, [PAGE, NEXT], []),
        (MODERN, {PAGE: (404, {})}, {"items": None, "failures": {PAGE: 404}}, [PAGE], []),
        ({}, {}, EMPTY, [], []),
        (legacy(), {}, EMPTY, [], []),
    ]
    # Distinct, reachable functions make the chosen source observable. None of the
    # three collection outcomes should cause a second traversal through legacy links.
    for pages, modern_result, page_reads, member_reads in [
        (PAGED, PARTIAL, [PAGE, NEXT], [GONE, A]),
        ({PAGE: (404, {})}, {"items": None, "failures": {PAGE: 404}}, [PAGE], []),
        ({PAGE: {"Members": []}}, EMPTY, [PAGE], []),
    ]:
        routes = {**pages, OLD: OLD_BODY}
        if name == "GoFish v0.27.0":
            cases.append((BOTH, routes, {"items": [OLD], "failures": {}}, [], [OLD]))
        else:
            cases.append((BOTH, routes, modern_result, page_reads, member_reads))
    owner = {**MODERN, **legacy(OLD, GONE, A)}
    routes = {**MEMBERS, OLD: OLD_BODY, PAGE: {"Members": [B_BODY]}}
    if name == "GoFish v0.27.0":
        cases.append((owner, routes, {"items": [OLD, A], "failures": {GONE: 404}}, [], [OLD, GONE, A]))
    else:
        cases.append((owner, routes, {"items": [B], "failures": {}}, [PAGE], []))
    for owner, routes, expected, pages, members in cases:
        check(name, command, "device-pcie-functions", owner, routes, expected, pages, members,
              owner_uri=DEVICE)
    print(f"{name}: {len(cases)} PCIe function inventory cases passed")


def check_strict_reader(command):
    # The strict API reads a nonempty legacy array first and stops at the first 404.
    cases = [
        (MODERN, {**MEMBERS, PAGE: {"Members": links(B, GONE, A)}},
         error("http"), [PAGE], [B, GONE]),
        ({**MODERN, **legacy(B, GONE, A)}, {**MEMBERS, PAGE: {"Members": []}},
         error("http"), [], [B, GONE]),
        (BOTH, {**PAGED, OLD: OLD_BODY},
         ok(value([project(OLD_BODY, "function", "moonredfish")])), [], [OLD]),
        ({}, {}, ok(MISSING), [], []),
        ({"PCIeFunctions": None}, {}, ok(NULL), [], []),
        (legacy(), {}, ok(value([])), [], []),
    ]
    for owner, routes, expected, pages, members in cases:
        check("moonredfish", command, "device_functions", owner, routes, expected, pages, members,
              owner_uri=DEVICE, mode="pcie", manifest=PREFIX)
    print(f"moonredfish: {len(cases)} strict PCIe function regressions passed")


def main():
    with tempfile.TemporaryDirectory(prefix="moonredfish-pcie-functions-") as tmp:
        for name, command in build_adapters(Path(tmp), moonbit_only=False).items():
            check_cases(name, command)
            if name == "moonredfish":
                check_strict_reader(command)


if __name__ == "__main__":
    main()
