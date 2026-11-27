# moonredfish

[简体中文](README.zh-CN.md)

**Version 0.2.0.** See [Install and examples](#install-and-examples) for the Mooncakes command and the source or local ZIP alternatives. For changes from 0.1.0, see the [changelog](CHANGELOG.md).

A small Redfish inventory client for **MoonBit native** applications. An independent,
personally maintained Apache-2.0 project, not a DMTF certification or a GoFish port.

The proposed full GoFish alignment is documented in the [draft parity plan](docs/GOFISH_PARITY.md).
Read-only compatibility targets the pinned GoFish version.
See the [account repairs](docs/gofish/READONLY-10.md),
[ActionInfo defaults/Double boundaries](docs/gofish/READONLY-11.md),
[unsupported metadata discovery](docs/gofish/READONLY-12.md),
[typed Key reads](docs/gofish/READONLY-13.md),
[account Key collections](docs/gofish/READONLY-14.md),
[typed resource GETs and certificate defaults](docs/gofish/READONLY-15.md),
[direct typed collections](docs/gofish/READONLY-16.md),
[account/role navigation and return-type migration](docs/gofish/READONLY-17.md),
[service singleton inline/GET/nil lifecycle](docs/gofish/READONLY-18.md),
[certificate owner/Boot collections and return migration](docs/gofish/READONLY-19.md),
[certificate location/subject arrays and partial results](docs/gofish/READONLY-20.md),
[typed VirtualMedia reads and URI contracts](docs/gofish/READONLY-21.md),
[VirtualMedia collections and owner result migration](docs/gofish/READONLY-22.md),
[Role nil navigation and account SNMP metadata](docs/gofish/READONLY-23.md),
[AccountService policy reads](docs/gofish/READONLY-24.md),
[exact numeric policy reads](docs/gofish/READONLY-25.md),
[external provider core views and navigation](docs/gofish/READONLY-26.md),
[MFA settings and certificate collections](docs/gofish/READONLY-27.md) and the
[39-case evidence and concrete decisions](docs/gofish/READONLY-01.md). Current subset
support is not complete GoFish equivalence. [Network configuration reads](docs/gofish/READONLY-02.md)
now include DHCPv4/DHCPv6, SLAAC, DNS and interface policies under the existing Field API.
[PCIe inventory](docs/gofish/READONLY-03.md) adds device/function reads and explicit topology
navigation. [Boot/Secure Boot reads](docs/gofish/READONLY-04.md) add boot configuration,
options, current/next Secure Boot state, databases and signatures. [Task reads](docs/gofish/READONLY-05.md)
add service discovery, status/progress/messages and explicit subtask/created-resource links.
[Certificate reads](docs/gofish/READONLY-06.md) add metadata/identities and service/location,
System/Boot/database and subject navigation. [Virtual-media reads](docs/gofish/READONLY-07.md)
add reported media state, System/Manager collections and separate certificate sources.
[Action metadata](docs/gofish/READONLY-08.md) adds selected parameters, allowable-value queries
and explicit annotation reads. [Account/role reads](docs/gofish/READONLY-09.md) add reported
identity/state/privileges and explicit links without changing accounts or inferring access. Open compatibility choices are in the [combined review](docs/gofish/DECISIONS.md).

## Scope

- Verified HTTPS using system roots or an application-managed CA file.
- ServiceRoot discovery, Systems, Chassis, Managers and arbitrary read-only GETs.
- Session creation/deletion, with tokens held only in an opaque client.
- Collection pagination, duplicate suppression, cycle detection and page limits.
- Per-request timeouts and bounded response bodies. No redirects or automatic retries.
- Original JSON retained for optional/OEM properties instead of a large generated schema.
- Typed System/Chassis/Manager summaries, Processor/Memory inventory, legacy
  Thermal/Power and modern Sensor/Fan/PowerSupply reads. Missing, null and zero stay distinct.
- Synthetic fixtures verify selected read-only Swordfish relationships in 0.2.0.
  A storage group can report its [declared volumes](docs/gofish/PUBLIC-EVIDENCE.md#declared-storage-group-volumes)
  and its [LUN-to-volume mappings](docs/gofish/PUBLIC-EVIDENCE.md#storage-group-volume-mappings) independently.
  For a volume, the SDK follows [pools allocated from that volume](docs/gofish/PUBLIC-EVIDENCE.md#pools-allocated-from-a-volume)
  and [cache source and data volume links](docs/gofish/PUBLIC-EVIDENCE.md#declared-volume-cache-links).

**Boundary:** inventory reads plus authentication lifecycle only. There are no APIs for
power reset, firmware updates, account changes, PATCH, or arbitrary POST/DELETE. Storage
writes, event subscriptions, task polling and Basic authentication are unsupported. The SDK
claims neither full Swordfish conformance nor vendor compatibility. Tests use synthetic
local HTTP/HTTPS services, not physical BMCs. Creating a
session changes server state, even though inventory operations are read-only.

## Typed hardware inventory (0.2.0)

Use `resource.system_info()`, `.chassis_info()` and `.manager_info()` for common
asset/health fields. `client.processors(system)`, `memory(system)`, `thermal(chassis)`,
`power(chassis)` and `sensors(chassis)` follow advertised links. Modern subsystem
readers expose Fans and PowerSupplies without guessing paths or swallowing 403/404.
All selected properties use `Field[T]` (`Missing`, `Null`, `Value`), retain original
JSON, and preserve unknown status strings. There is no full schema generation.

```mbt check
///|
test "typed hardware keeps zero distinct from unavailable" {
  let system = @moonredfish.parse_resource("/redfish/v1/Systems/demo", {
    "Model": null,
    "ProcessorSummary": { "Count": 0 },
  }).system_info()
  assert_true(system.model is Null)
  assert_true(system.serial_number is Missing)
  assert_eq(system.processor_count.value(), Some(0))
}
```

Run `moon run examples/hardware --target native` for a safe offline example, or
pass an authorized HTTPS endpoint for count-only inventory. Optional authentication
uses the same protected environment variables as `session_inventory`. See the
[typed inventory guide](docs/INVENTORY.md) for units, link semantics, modern-resource
limits and the runnable workflow. Raw inventory can contain private identifiers;
review and redact it before sharing.

## Extended inventory (0.2.0)

Storage/Drive/Volume, EthernetInterface/NetworkAdapter, LogService/LogEntry,
SoftwareInventory and current BIOS Attributes now have selected read-only views.
Explicit link methods retain three-state fields and per-operation traversal budgets.
There is no firmware update, BIOS write, log clearing or network control.
Run `moon run examples/extended --target native` for the safe offline example.
See the [extended inventory contract](docs/INVENTORY.md#extended-read-only-inventory--扩展只读清单)
for numeric bounds, API links, privacy and deliberate model limits.

Run `moon run examples/version_inventory --frozen --target native` to list firmware and
software versions, reported status and related resource URIs from an in-memory snapshot.
To see which components each firmware image declares and whether it reports `Active` or `Staged`, run the same example on the saved fixture.

```sh
moon run examples/version_inventory --frozen --target native -- --archive tools/fixtures/firmware-related-items.json
```

Read saved log records to compare each event time with its record creation time and inspect its reported generator, sensor number and source URI.

```sh
moon run examples/log_metadata --frozen --target native -- \
  tools/fixtures/power-cooling-locations.json \
  /redfish/v1/Chassis/rack/LogServices/SEL
```

Read a saved system's memory domains, chunks and declared DIMM references. The example shows sizes in MiB, domain mirroring and sparing capabilities, and each chunk's own protection flags and media location. Each domain and chunk has a separate status line. Omitted fields appear as `not reported` and explicit nulls as `null`.

```sh
moon run examples/memory_domains --frozen --target native -- \
  tools/fixtures/system-memory-domains.json /redfish/v1/Systems/host
```

Version 0.2.0 includes both network reports below. Run them from a prepared source checkout or [prepare an unpacked ZIP for offline use](docs/INVENTORY.md#running-the-network-reports-from-a-local-zip).

Read one archived port's physical width, current speed and link configuration rows as JSON. Each row keeps its advertised speeds, autonegotiation settings and allowed speed/width pairs together. [Report fields and example](docs/INVENTORY.md#saved-port-capabilities-as-json)

```sh
moon run examples/port_speeds --frozen --target native -- --port-capabilities-json \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1
```

For one saved network function, export its virtual-function counts, supported protocols, Ethernet and InfiniBand MTUs, and directional limits in one JSON document. [Function report fields](docs/INVENTORY.md#saved-network-function-capabilities-as-json)

```sh
moon run examples/port_speeds --frozen --target native -- --function-capabilities-json \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

## Install and examples

Once Mooncakes lists version 0.2.0, run this command in your application's module:

```sh
moon add pangbit/moonredfish@0.2.0
```

Before it is listed, run the examples from the 0.2.0 source checkout or [use a local 0.2.0 ZIP](docs/INVENTORY.md#running-the-network-reports-from-a-local-zip). If your application must stay on the older 0.1.0 SDK, pin `pangbit/moonredfish@0.1.0` instead.

Version 0.2.0 requires native MoonBit 1.0.0-rc1 or later and
`moonbitlang/async` 0.22.1. To install the exact compiler used in CI on macOS
arm64 or Linux x86_64, run:

```sh
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- '1.0.0-rc1+3c0520448'
export PATH="$HOME/.moon/bin:$PATH"
moonc -v
```

The first token should be `v1.0.0-rc1+3c0520448`. Networking/TLS uses the official async library.
Linux CI needs OpenSSL and zlib development packages; consult the
[async project](https://github.com/moonbitlang/async) for platform dependencies.

From a checkout, run the default example without any network access:

```sh
moon run examples/offline --target native
```

To inspect storage health offline, run the [saved storage health example](docs/INVENTORY.md#saved-storage-health). It lists the service’s groups, connections and endpoints, then shows the volumes declared by the group you select.

For a complete inventory from a synthetic service root, run
`moon run examples/inventory_snapshot --target native` from the 0.2.0 module root.
The PCIe device and function links identify two drives that also appear in the RAID volume.
The example uses `Client::from_inventory` to read CPU and DIMM inventory, RAID
members and spares, and chassis temperature. CPU and DIMM each have two
advertised pages; one member in each collection returns HTTP 404. The example
prints both failed URIs and keeps readable CPUs and DIMMs in service order
with their URIs, core counts or capacity. The RAID1 example reports block
size and capacity separately for members and its dedicated spare. Two RAID5
volumes each demonstrate a different failure: an unavailable member or an
unavailable dedicated spare. Each failure is labeled with its role and URI,
and readable drives stay in their advertised order and role.
The snapshot also covers the root's independent `Storage` collection: a
member 404 does not hide the readable subsystems or the volume advertised by
one of them. That volume's declared drive members and dedicated spares are
printed separately, even when one member's resource returns 404. This is
distinct from `StorageServices`, `StorageSystems` and
the storage listed by an individual computer system.
In the two-page system storage
collection, the middle subsystem returns HTTP 404. `system.storage(client)`
reports its URI and returns both the disk shelf and the RAID array in service order.
The shelf also has an unreadable drive. `storage.drives(client)` reports that
drive's URI and retains the two readable disks before the example lists the RAID volume.
One advertised system and one chassis also return HTTP 404.
`client.list_systems(root)` and `client.list_chassis(root)`
report each failure by URI and return the readable members. The example prints
the chassis's own health and rollup, and temperature rows with sensor URIs and
units. A missing sensor reports HTTP 404 without hiding the other temperatures;
a reading of zero, an unreported reading and explicit null remain distinct.
The example then follows the chassis event log
across two pages. A missing entry leaves the warning and recovery messages
visible with their creation times and severities. All log text is synthetic.

To locate an incomplete DIMM read, call
`system.memory_with_page_diagnostic(client)`. It returns the same partial
inventory plus the first failed collection page when known: its page number,
path without query, and reason. Member failures remain in the original result.
The diagnostic does not reissue requests or expose pagination tokens. The
[missing-page example](examples/inventory_snapshot/continuation_wbtest.mbt)
also shows how a caller retaining the complete, unchanged input to
`Client::from_inventory` can recover the exact continuation URI offline.

With dependencies cached, run `python3 tools/test_packaged_inventory.py` from the
checkout. It runs the inventory program with both synthetic and local-file
inputs, plus missing-page and exact capacity tests, in a separate consumer
module using the source-derived local ZIP.

To summarize a Redfish archive you already saved, pass its local file to the same
example:

```sh
moon run examples/inventory_snapshot --frozen --target native -- --archive snapshot.json
```

This reports captured CPU and DIMM inventory, RAID volume drive roles, and
chassis health and temperature. It never contacts a BMC. Missing resources or
continuations are reported as an incomplete capture, not as HTTP 404.
Append `--json` for one versioned, redacted report on stdout; the default
text output and exit behavior are unchanged. Add `--include-direct-drives`
to inspect storage subsystems' declared drives separately from RAID roles.
Add `--include-storage-hosts` to inspect storage declared by a separate root
`StorageSystems` catalog without treating it as ordinary system storage.
`--include-storage-services` separately shows volumes declared by Swordfish
storage services. Use `--require-captured` in scripts to keep the report but exit with status 2
when the attempted archive reads are incomplete.
[Archive format and limits](docs/INVENTORY.md#reading-a-local-inventory-archive)

To compare two snapshots of the same storage subsystem, run
`python3 tools/test_packaged_inventory.py --drive-diff` with cached dependencies.
The packaged example matches full drive URIs. It shows a withdrawn declaration,
a still-declared drive returning HTTP 404, and a newly declared drive with the
same name and local ID as the withdrawn one. To compare two already saved local
archives, pass the files and known storage URI explicitly:

```sh
moon run examples/drive_snapshot_diff --frozen --target native -- --archives earlier.json later.json /redfish/v1/Storage/catalog/B
```

For one RAID volume, select its exact URI with `--volume` after the two file
paths. The report compares member drives and dedicated spares separately;
an unreported role never counts as a withdrawal.

```sh
moon run examples/drive_snapshot_diff --frozen --target native -- --archives earlier.json later.json --volume /redfish/v1/Storage/catalog/B/Luns/primary
```

Append `--json` to either two-archive command for a versioned comparison on
stdout. It reports drive membership separately from whether a response was
saved and omits names and URI queries. Add `--require-captured` to keep the
report but exit with status 2 when either role comparison is incomplete.
The default text and exit behavior are unchanged.

The archive modes never contact a BMC. A declared drive with no saved response
is `not captured in this snapshot`, not HTTP 404.
[Archive format and limits](docs/INVENTORY.md#comparing-drive-snapshots)

### Using the SDK in a native application

After adding the dependency, import `pangbit/moonredfish` in the consuming package's `moon.pkg`.

```mbt check
///|
test "parse synthetic inventory" {
  let node = @moonredfish.parse_resource("/redfish/v1/Systems/demo", {
    "Id": "demo",
    "Name": "Synthetic server",
    "PowerState": "On",
  })
  assert_eq(node.string("PowerState"), Some("On"))
}
```

A native async application creates `Client::new("https://bmc.example.invalid")` and
calls `service_root()`, `systems()`, `chassis()`, `managers()`, `get(path)`, or `members(path)`.
`members` returns URIs;
the inventory methods fetch the corresponding resources sequentially.

```sh
# Only with authorization for the target. This example performs anonymous HTTPS reads.
moon run examples/inventory --target native -- https://authorized-bmc.example.invalid
```

### Scoped sessions in 0.2.0

The 0.1.0 SDK provides `login` and `logout` for manual sessions. Version 0.2.0 accepts the same `Client::new` arguments and adds `with_session`. When upgrading a consumer that matches every `RedfishError` variant, update that match for the new cases. [Migration example](CHANGELOG.md)

Authenticated applications can use `with_session(username, password, body)` for a
scoped session: it returns the body's result only after attempting logout on normal
return, error or cancellation. Cleanup is cancellation-protected but still bounded by
`timeout_ms`. If body and cleanup both fail, the cleanup error takes precedence; failed
logout keeps the local session for an explicit retry. Never change session state or
share the client concurrently inside the body. Overlapping login/logout calls are
rejected with `SessionBusy`, instead of issuing duplicate lifecycle requests.

For manual control, call `login(username, password)` before reads and `logout()`
afterward, including your own error/cancellation cleanup path. There is no background
re-login or automatic logout in the basic login/logout methods. Login reads
ServiceRoot `Links.Sessions` without traversing SessionService. If that link is absent,
or root access returns 401/403, it uses `/redfish/v1/SessionService/Sessions`. An unsafe
or malformed advertised link is rejected, not silently replaced. The resulting session
Location must be one direct child of the selected collection. Discovery accepts only
paths ending in `/Sessions` (optionally followed by `/`), so a mistaken link to Systems
or another non-session collection cannot redirect login or logout there. This is a
deliberate compatibility restriction; unconventional collection names are rejected. Serialize login/logout on each client,
and do not overlap lifecycle changes with other requests on the same client. A failed
or cancelled login may already have created a remote session. Do not automatically retry
it; inspect session state through authorized management tooling.

Version 0.2.0 adds `examples/session_inventory`. It reads `REDFISH_USERNAME`, `REDFISH_PASSWORD` and optional
`REDFISH_CA_FILE` from the application environment, performs HTTPS inventory reads,
prints counts only, and uses `with_session` to attempt logout on success, failure or cancellation. The cleanup
request still has a timeout and can fail. A logout failure makes the example fail rather
than claiming cleanup succeeded. Environment variables avoid command-line arguments,
but are not a secret vault: protect the launching process and never commit a `.env` file.

```sh
# Supply the environment through your trusted launcher. Do not paste passwords here.
moon run examples/session_inventory --target native -- https://authorized-bmc.example.invalid
```

The mock runner below tests this actual executable with synthetic credentials and a
local TLS server, including logout after a failed inventory request. No device access
is needed to review the authenticated workflow.

## Safety and limits

- Construction performs no I/O. HTTPS is required except for explicitly enabled loopback
  HTTP mocks (`allow_loopback_http=true`). TLS verification cannot be disabled.
  `ca_file=...` trusts a specific application-managed PEM CA file.
- Followed links must be origin-relative `/redfish/v1` paths. Absolute links, encoded
  path segments, traversal, fragments, backslashes and controls are rejected. Query
  strings may contain percent escapes. This safety-first subset can reject otherwise
  valid vendor URIs.
- Defaults: 10-second per-request timeout, 4 MiB per response body, 100 collection pages.
  Each request closes its connection. No connection pool or cache is maintained.
  `members`, `systems`, `chassis` and `managers` additionally share a per-operation
  60-second deadline (`operation_timeout_ms`), a 10,000-unique-member limit
  (`max_members`), and a 16 MiB aggregate response-body budget
  (`max_total_response_bytes`). These are transfer budgets, not exact heap-size limits.
  Limits raise `OperationTimeout`, `MemberLimit` or `TotalResponseTooLarge`, with no
  partial result returned. Inventory budgets include root discovery, every collection
  page and all member GETs. Each call has its own budget. A paged collection is not a
  snapshot: changes on the service can still cause omissions; nextLink queries remain
  opaque and duplicate suppression does not guarantee snapshot consistency.
- Non-2xx GET responses produce `HttpStatus(status)` without echoing response bodies.
  Enable `detailed_errors=true` to receive `DetailedHttpStatus(info)` with status,
  the standard `error.code`, and at most 16 distinct ExtendedInfo `MessageId` values.
  Identifiers are limited to 256 ASCII identifier characters; free-form messages,
  arguments, resolutions, headers and bodies are not retained. These identifiers are
  still server-provided data, not safe-to-publish guarantees. The default `HttpStatus`
  behavior is unchanged. This is not a full message-registry decoder.
  JSON must be valid UTF-8 without duplicate keys. Transport/TLS errors remain
  async-library errors.
- Missing properties remain optional. Raw `Resource.json` may contain private inventory;
  redact it before logging or sharing. Never commit credentials, tokens, private hosts,
  actual hardware identifiers or raw captures.

## Verification

```sh
moon update
moon check --target native --deny-warn
moon test --target native --deny-warn
moon run examples/offline --target native
python3 tools/test_mock.py
moon info --target native
moon fmt --check
moon package --list
```

The integration script needs Python 3 and OpenSSL. It starts loopback servers on dynamic
ports, generates a temporary certificate, and verifies session lifecycle, discovery,
pagination/deduplication, unsafe-link and redirect rejection, malformed JSON, HTTP errors,
body/page/time limits, untrusted certificate and hostname-mismatch rejection, and
successful custom-CA HTTPS. It also checks the authenticated example's success/error
cleanup and verifies that its output excludes credentials, tokens and response bodies.
All data in this runner is synthetic. It never uses a real BMC or external test service. Launch it via
Python rather than directly running `examples/integration`.

The SDK review workflow checks and builds native code on Linux x86_64 and macOS arm64.
It runs in-memory tests for system discovery, inventory snapshots, DIMM pagination,
processors, volume members and spares, and chassis sensors. Separate package consumers
verify the inventory snapshot, DIMM continuation, exact drive capacity, and drive
membership comparison. Check the workflow run for the exact commit. Device
interoperability, other platforms, and full Redfish conformance remain unverified
until separately tested.

## References and design

- [DMTF Redfish](https://www.dmtf.org/standards/redfish): protocol reference.
- [GoFish](https://github.com/stmcginnis/gofish), BSD-3-Clause: comparison project, a mature
  Go client covering Redfish/Swordfish, many typed resources, and actions. moonredfish
  takes inspiration from its client/discovery/inventory usage, not its source, branding,
  coverage or compatibility claims. It is not API-compatible with GoFish.
- [moonbitlang/async](https://github.com/moonbitlang/async), Apache-2.0: HTTP, networking,
  TLS, cancellation and timeouts. These layers are reused rather than reimplemented.

The current release boundary is read-only inventory. The full GoFish target includes all
public typed capabilities; raw JSON does not close missing APIs. Implementation proceeds
in reviewable batches under the parity plan.

For an independent shape check, run `python3 tools/test_reference.py`. It downloads
seven SHA-256-pinned public DMTF mockup files and serves them on loopback. It is an
optional local check. The GoFish comparison below uses the same inputs. Scope and
copyright attribution are documented in [docs/REFERENCE.md](docs/REFERENCE.md); it is not real-device testing.

For a small side-by-side check, run `python3 tools/test_gofish.py` with Go 1.21+ installed
(verified with Go 1.24.0). It compares selected inventory fields against GoFish v0.27.0
and the pinned source data, then checks shared pagination, error, session and TLS behavior
on a synthetic loopback service. GoFish is a test-only dependency, not part of the MoonBit
library. Run `python3 tools/test_extended.py` for the storage, network, logs, firmware
and BIOS comparison. See [docs/COMPARISON.md](docs/COMPARISON.md) for
the result, intentional differences and limitations.

For a concise reproducible review, see [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md).

See [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md) and [LICENSE](LICENSE).
