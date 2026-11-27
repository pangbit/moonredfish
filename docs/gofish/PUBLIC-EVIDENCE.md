# Public verification evidence / 公开验证记录

The results below summarize historical synthetic loopback comparisons with GoFish
v0.27.0 (`4cc897fb5c172996e8f34a31a5d1012b45a287a7`). Each result belongs to
the batch that produced it. The maintainer keeps the original reports and logs
with their source and execution records. References to [GoFish v0.28.0](https://github.com/stmcginnis/gofish/releases/tag/v0.28.0)
below describe upstream source changes only. Defect exceptions follow the
[two-DMTF rule](EXCEPTIONS.md).

下表汇总各批次针对固定 GoFish v0.27.0 的合成回环对照。每项结果归属实际运行批次。
完整报告、日志及当次源码和执行记录由维护者留存。

## Historical comparisons / 历史对照

Counts are **selected agreements / both reject / recorded differences**. Error types
can differ when both clients reject. Recorded differences include selected result,
error representation and request-path differences. Shared rows combine identical
counts from repeated comparisons.

计数依次为**选定观测一致 / 双方拒绝 / 已记录差异**。双方拒绝时仍可能有不同错误类型。
已记录差异包括返回值、错误表示和请求路径。结果计数一致的重复对照共用一行。

| Batch / 批次 | Scope and current harness / 范围与现有脚本 | Recorded platform / 平台 | Counts / 计数 |
| --- | --- | --- | ---: |
| [09](READONLY-09.md) | [Account and role inventory](../../tools/test_account.py) | macOS arm64 | 13 / 3 / 15 |
| [10](READONLY-10.md), [11](READONLY-11.md) | [Account defaults](../../tools/test_account.py) | macOS arm64 and Linux x86_64 | 21 / 5 / 8 |
| [10](READONLY-10.md) | [ActionInfo numeric fields](../../tools/test_action_info.py) | macOS arm64 | 19 / 7 / 11 |
| [11](READONLY-11.md) | [ActionInfo defaults and Double boundaries](../../tools/test_action_info.py) | macOS arm64 and Linux x86_64 | 34 / 10 / 3 |
| [12](READONLY-12.md) | [Unsupported ActionInfo discovery](../../tools/test_action_info.py) | macOS arm64 and Linux x86_64 | 50 / 12 / 1 |
| [13](READONLY-13.md) | [Key reads](../../tools/test_key.mbtx) | macOS arm64 and Linux x86_64 | 11 / 4 / 0 |
| [14](READONLY-14.md) | [Account Key collections](../../tools/test_key_collection.mbtx) | macOS arm64 and Linux x86_64 | 15 / 0 / 4 |
| [15](READONLY-15.md) | [Typed GETs and certificate reads](../../tools/test_resource_reads.mbtx) | macOS arm64 and Linux x86_64 | 30 / 4 / 10 |
| [16](READONLY-16.md) | [Direct typed collections](../../tools/test_typed_collections.mbtx) | macOS arm64 and Linux x86_64 | 21 / 0 / 12 |
| [17](READONLY-17.md), [23](READONLY-23.md) | [Account and role navigation](../../tools/test_account_navigation.mbtx) | macOS arm64 and Linux x86_64 | 22 / 0 / 0 |
| [18](READONLY-18.md) | [Service singleton lifecycle](../../tools/test_service_links.mbtx) | macOS arm64 and Linux x86_64 | 36 / 0 / 0 |
| [19](READONLY-19.md), [20](READONLY-20.md) | [Certificate owner and Boot collections](../../tools/test_certificate_navigation.mbtx) | macOS arm64 and Linux x86_64 | 52 / 0 / 0 |
| [19](READONLY-19.md) | [Certificate reads after owner navigation changes](../../tools/test_resource_reads.mbtx) | macOS arm64 and Linux x86_64 | 37 / 4 / 3 |
| [20](READONLY-20.md) | [Certificate link arrays](../../tools/test_certificate_link_arrays.mbtx) | macOS arm64 and Linux x86_64 | 26 / 0 / 2 |
| [20](READONLY-20.md) | [Certificate reads after link-array changes](../../tools/test_resource_reads.mbtx) | macOS arm64 and Linux x86_64 | 39 / 4 / 1 |
| [21](READONLY-21.md) | [VirtualMedia reads](../../tools/test_virtual_media_reads.mbtx) | macOS arm64 and Linux x86_64 | 24 / 5 / 9 |
| [22](READONLY-22.md) | [VirtualMedia owner collections](../../tools/test_virtual_media_navigation.mbtx) | macOS arm64 and Linux x86_64 | 41 / 0 / 0 |
| [22](READONLY-22.md) | [VirtualMedia reads after owner navigation changes](../../tools/test_virtual_media_reads.mbtx) | macOS arm64 and Linux x86_64 | 30 / 5 / 3 |
| [23](READONLY-23.md) | [Role links and SNMP settings, including budget repair](../../tools/test_account_settings.mbtx) | macOS arm64 and Linux x86_64 | 22 / 3 / 1 |
| [24](READONLY-24.md), [25](READONLY-25.md), [26](READONLY-26.md) | [AccountService policy and navigation](../../tools/test_account_service.mbtx) | macOS arm64 and Linux x86_64 | 13 / 4 / 1 |
| [25](READONLY-25.md) | [AccountService numeric policy](../../tools/test_account_policy.mbtx) | macOS arm64 and Linux x86_64 | 14 / 12 / 1 |
| [26](READONLY-26.md), [26-FIX](READONLY-26-FIX.md) | [External providers, including inline owner repair](../../tools/test_external_account_provider.mbtx) | macOS arm64 and Linux x86_64 | 29 / 7 / 1 |
| [27](READONLY-27.md) | [MFA settings and certificate links](../../tools/test_account_mfa.mbtx) | macOS arm64 and Linux x86_64 | 11 / 4 / 1 |
| [27 casing repair](READONLY-27-FIX.md) | [MFA casing and certificate links](../../tools/test_account_mfa.mbtx) | macOS arm64 and Linux x86_64 | 18 / 7 / 1 |
| [28](READONLY-28.md) | [CertificateService, Locations and Enrollment reads](../../tools/test_certificate_service.mbtx) | Linux x86_64 | 41 / 5 / 3 |
| [29](READONLY-29.md) | [Non-secret ACME/CSR enrollment metadata](../../tools/test_certificate_service.mbtx) | Linux x86_64 | 47 / 10 / 3 |
| [30](READONLY-30.md) | [Key metadata and enum domain](../../tools/test_key.mbtx) | Linux x86_64 | 12 / 6 / 0 |
| [31](READONLY-31.md) | [KeyPolicy reads and remaining enum constants](../../tools/test_key_policy.mbtx) | Linux x86_64 | 15 / 4 / 1 |
| [32](READONLY-32.md) | [KeyService reads and NVMe-oF navigation](../../tools/test_key_service.mbtx) | Linux x86_64 | 14 / 1 / 1 |
| [33](READONLY-33.md) | [SessionService reads and Sessions navigation](../../tools/test_session_service.mbtx) | Linux x86_64 | 15 / 4 / 1 |
| [34](READONLY-34.md) | [Settings models and maintenance links](../../tools/test_settings.mbtx) | Linux x86_64 | 17 / 6 / 1 |
| [35](READONLY-35.md) | [SettingsAttributes helpers](../../tools/test_settings_attributes.mbtx) | Linux x86_64 | 38 / 6 / 0 |
| [36](READONLY-36.md) | [TaskService metadata and Tasks navigation](../../tools/test_task_service.mbtx) | Linux x86_64 | 15 / 1 / 6 |
| [37](READONLY-37.md) | [Task metadata, SubTasks and CreatedResources](../../tools/test_task_metadata.mbtx) | Linux x86_64 | 18 / 2 / 5 |
| [38](READONLY-38.md) | [VirtualMedia metadata and certificate navigation](../../tools/test_virtual_media_metadata.mbtx) | Linux x86_64 | 17 / 2 / 1 |
| [39](READONLY-39.md) | [BootOption metadata and RelatedItem navigation](../../tools/test_boot_option.mbtx) | Linux x86_64 | 11 / 3 / 3 |
| [40](READONLY-40.md) | [SecureBoot metadata and database navigation](../../tools/test_secure_boot.mbtx) | Linux x86_64 | 13 / 2 / 3 |
| [41](READONLY-41.md) | [SecureBootDatabase metadata and signature navigation](../../tools/test_secure_boot_database.mbtx) | Linux x86_64 | 14 / 2 / 2 |
| [42](READONLY-42.md) | [Signature metadata and collections](../../tools/test_signature.mbtx) | Linux x86_64 | 7 / 2 / 2 |
| [43](READONLY-43.md) | [SimpleStorage model and links](../../tools/test_simple_storage.mbtx) | Linux x86_64 | 17 / 5 / 3 |

The MFA and certificate-service comparisons keep `/outside` fixtures. MoonRedfish rejects
those same-host paths before sending the GET. GoFish follows them. The
[alignment decisions](DECISIONS.md) describe other open differences.

MFA 与证书服务对照保留 `/outside` 用例。MoonRedfish 在发送 GET 前拒绝这些同主机路径，
GoFish 会继续请求。其他已知差异见[对齐取舍](DECISIONS.md)。

For batches 28 onward, the table records the platform identified in the archived report.
Their checked-in harnesses construct the synthetic inputs independently.
第 28 批起，表中平台取自留存报告。检出中的脚本独立构造合成输入。

## Offline drive media life

Batch 44 compared `Drive.PredictedMediaLifeLeftPercent` with GoFish v0.27.0 on macOS
arm64. Five selected values agreed and both decoders rejected strings and booleans.
The fixture passes synthetic JSON directly to the decoders.

第 44 批在 macOS arm64 离线对照磁盘介质剩余寿命字段。5 项选定返回值一致，两端都拒绝
字符串和布尔值。夹具将合成 JSON 直接交给解码器。

```sh
python3 tools/test_drive_media_life.py
```

## Offline storage volume collection

Batch 45 used two synthetic volume pages and one missing member. The MoonBit
typed reader and GoFish v0.27.0's `Storage.Volumes` both retained two volumes in
service order and associated an HTTP 404 with the missing member URI. A
separate MoonBit test exercised the public method with absent, empty and unsafe
links. Both checks ran on macOS arm64 with in-memory inputs.

第 45 批用两页合成卷和一个缺失成员对照。MoonBit 类型化读取器和 GoFish v0.27.0 都按服务
顺序保留两个卷，并将 404 记在缺失成员的 URI 上。另一项 MoonBit 测试通过公开方法验证
缺失、空链接和不安全路径。两端均在 macOS arm64 使用内存输入复验。

```sh
moon test --frozen --target native --deny-warn ./storage_volumes_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageVolumesRetainsReadableMembers$' .
```

## Offline volume IO size

Batch 46 compared `Volume.OptimumIOSizeBytes` with GoFish v0.27.0 on macOS
arm64. Both decoders agreed on nine synthetic JSON inputs. A separate linked
volume fixture used in-memory responses and retained `9007199254740993` exactly
on both sides.

第 46 批在 macOS arm64 离线对照卷的最佳 I/O 大小。两端对 9 项合成 JSON 输入的
结果一致，另经内存响应读取链接卷，两端都精确保留 `9007199254740993`。

```sh
moon test --frozen --target native --deny-warn ./volume_io_size_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeOptimumIOSize$' .
```

## Offline processor enabled cores

Batch 47 compared `Processor.TotalEnabledCores` with GoFish v0.27.0 on macOS
arm64. Both decoders agreed on eight synthetic inputs, including 24 enabled
cores out of 32 and the nullable and integer boundaries.

第 47 批在 macOS arm64 对照处理器启用核数。两端在 8 项合成输入上的结果一致，覆盖
总核数 32、启用核数 24，以及可空行为和整数边界。

```sh
moon test --frozen --target native --deny-warn ./processor_enabled_cores_test.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestProcessorEnabledCores$' .
```

## Offline system logical processor count

Batch 48 compared `ProcessorSummary.LogicalProcessorCount` with GoFish v0.27.0 on
macOS arm64. Both decoders agreed on ten synthetic inputs, including two physical
processors and 64 logical processors, missing and null data, and UInt64 boundaries.

第 48 批在 macOS arm64 对照系统逻辑处理器汇总。两端在 10 项合成输入上结果一致，覆盖
2 个物理处理器与 64 个逻辑处理器、缺失和 null 值及 UInt64 边界。

```sh
moon test --frozen --target native --deny-warn ./system_logical_processors_test.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSystemLogicalProcessorCount$' .
```

## Offline system persistent memory capacity

Batch 49 compared `MemorySummary.TotalSystemPersistentMemoryGiB` with GoFish
v0.27.0 on macOS arm64. Eight synthetic inputs covered separate volatile and
persistent capacities, missing and null data, zero and invalid types.

第 49 批在 macOS arm64 对照持久内存容量。8 项合成输入覆盖独立的易失性与持久容量、
缺失、null、零和错误类型。

```sh
moon test --frozen --target native --deny-warn ./system_persistent_memory_test.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSystemPersistentMemory$' .
```

## Offline Ethernet interface MTU

Batch 50 compared `EthernetInterface.MTUSize` with GoFish v0.27.0 on macOS
arm64. Ten synthetic inputs covered reported MTUs, the Int64 bounds and
invalid inputs. MoonRedfish preserves omitted and null fields separately.
GoFish decodes both to nil.

第 50 批在 macOS arm64 对照以太网接口 MTU。10 项合成输入覆盖报告值、Int64 边界和
错误输入。MoonRedfish 区分字段缺失与显式 null，GoFish 对两者均返回 nil。

```sh
moon test --frozen --target native --deny-warn ./ethernet_mtu_test.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestEthernetMTU$' .
```

## Offline port link status

Batch 51 compared `Port.LinkStatus` with GoFish v0.27.0 on macOS arm64.
Eight synthetic inputs covered reported states, unknown and empty strings,
omission, null and invalid numeric zero. GoFish uses the empty string for
omission and null. MoonRedfish preserves those two states separately.

第 51 批在 macOS arm64 对照端口链路状态。8 项合成输入覆盖报告状态、未知字符串、
空字符串、缺失、null 和无效的数字零。GoFish 对缺失和 null 使用空字符串，
MoonRedfish 分别保留这两种状态。

```sh
moon test --frozen --target native --deny-warn ./port_link_status_test.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPortLinkStatus$' .
```

## Offline port current speed

Batch 52 reused the synthetic port fixture to compare `CurrentSpeedGbps` with
GoFish v0.27.0 on macOS arm64. Six inputs covered fractional and whole Gbps,
zero, omission, null and an invalid string. MoonRedfish retains an omitted
speed as `Missing`. GoFish uses nil for omission and null.

第 52 批复用合成端口夹具对照当前速率。6 项输入覆盖小数和整数 Gbps、零、缺失、
null 和错误字符串。MoonRedfish 将省略的速率保留为 `Missing`，GoFish 对缺失和
null 均返回 nil。

```sh
moon test --frozen --target native --deny-warn ./port_link_status_test.mbt --index 1
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPortCurrentSpeed$' .
```

## Offline port Ethernet interfaces

Batch 53 used a synthetic port linking two Ethernet interfaces in reverse
inventory order. GoFish v0.27.0 followed the linked URIs with an in-memory
client. MoonRedfish resolved the URIs returned by the accessor against the
synthetic inventory. Both selected the two advertised interfaces and kept
their Mbps and MTU values with the corresponding interfaces. The port's own
speed remained in Gbps. MoonRedfish also checked missing, null, empty and
invalid links. HTTP transport was untested in this batch.

第 53 批使用合成端口，以与资产清单相反的顺序关联两张网卡。GoFish v0.27.0 通过内存
客户端按 URI 读取，MoonRedfish 按访问器返回的 URI 查找合成清单。两者都选中所声明的两张
网卡，并保留各自的 Mbps 和 MTU，端口速率仍为 Gbps。MoonRedfish 另测了缺失、null、
空数组和无效链接。本批未运行实际 HTTP。

```sh
moon test --frozen --target native --deny-warn ./port_link_status_test.mbt --index 2-4
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPortEthernetInterfaceLinks$' .
```

## Offline drive bus speeds

Six synthetic drive bodies cover distinct capable and negotiated speeds,
fractional Gbit/s, zero, omission and explicit null. MoonRedfish preserves
`Missing` and `Null`. GoFish v0.27.0 returns nil for both. Two further bodies
contain an invalid speed. GoFish rejects the drive during decoding. MoonRedfish
reports the error when that speed is requested and can still read the other one.

六个合成磁盘输入核对最高速率和协商速率的独立取值。另两例核对类型错误；
MoonRedfish 在读取相应字段时报告错误。以下测试均使用内存数据。

```sh
moon test --frozen --target native --deny-warn drive_speeds_test.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDriveBusSpeeds$' .
```

## Saved drive asset and version strings

The built-in demo gives a single synthetic drive distinct asset, stock, installed
part, spare part, serial, revision, firmware and hardware strings. The fixed
GoFish Drive model uses independent Go strings for all eight. Its decoder returns
the empty string for both omitted and null properties. MoonRedfish preserves
the saved property's presence as well as its text. The sparse case retains an
installed part and revision alongside unreported identifiers and versions.
[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)

```sh
moon test drive_identifiers_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSavedDriveAssetVersions$' .
moon run examples/hardware --frozen --target native -- --drive-identity-demo
```

## Saved drive physical inventory

The [saved drives](../../tools/fixtures/chassis-drives.json) include a
`Drive2_5` drive in a `Drive3_5` slot reporting 7200.5 RPM. Another drive
reports a future form factor, a null slot and zero RPM. The third reports only
its slot. GoFish v0.27.0 decodes both form factors as strings and the RPM as
a floating-point pointer. Its enum zero value collapses missing and null to
the empty string, and both absent RPM states decode to nil. MoonRedfish keeps
each saved property's presence. [DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)

```sh
moon test drive_speeds_test.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSavedDrive(PhysicalInventory|SlotProtocols)$' .
moon run examples/hardware --frozen --target native -- --drive-physical-demo
```

The same archive has drive B report current `SAS`, slot protocols
`["SATA", null, "SAS", "SATA", "FutureFabric"]`, and `Multipath: false`.
Drive A reports an empty slot list with true. The pure GoFish decoder keeps
the order and duplicates, maps a null entry to its empty protocol string, and
decodes a missing or null multipath flag to false. MoonRedfish preserves the
original presence of the list, its entries and the flag.

Drive B separately reports `LocationIndicatorActive: false`, legacy
`IndicatorLED: "Blinking"` and `ReadyToRemove: true`. Drive L reports only
the future LED text `"FutureMode"` among these fields. The pure GoFish decoder
retains this text, uses a boolean pointer for the modern locator flag, and
decodes missing or null readiness to false. MoonRedfish retains the three
properties' original presence. Drive v1.11.0 deprecated `IndicatorLED`.

```sh
moon test drive_spare_observations_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSavedDriveLocatorAndReadiness$' .
```

Drive B reports a disabled write cache and `Revertible`. Drive A reports an
enabled cache and the unknown policy `FuturePolicy`. Drive L omits the cache
flag and reports a null policy. The pure GoFish decoder retains policy text,
including unknown values. Missing or null fields decode to the Go zero values
(false and the empty string). MoonRedfish preserves those presence states.

```sh
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSavedDriveCacheAndSparePolicy$' .
```

## Offline drive block size

DMTF defines `BlockSizeBytes` as a read-only, nullable integer measured in bytes.
The pinned GoFish model declares the field as `*int`. [DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json) · [GoFish v0.27.0 Drive](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L210-L212)

Twelve synthetic payloads pair a drive's capacity and both bus speeds with an
omitted, null, zero, 512-byte, 4096-byte, large or malformed block size.
MoonRedfish and 64-bit GoFish v0.27.0 retain the integer 9007199254740993
and reject overflow, decimal tokens and wrong types. GoFish represents both
omission and null as nil. MoonRedfish distinguishes them. Three more cases
each give a different sibling measurement a wrong type. The independent
MoonRedfish view retains the other readings. GoFish reports a decode error for
the drive. A MoonRedfish-only case checks a large value after its JSON spelling
has been discarded.

同一份合成磁盘清单同时提供容量、块大小和两种速率。64 位 GoFish 和 MoonRedfish
均精确保留超过 2^53 的整数字面值。MoonRedfish 另测了字段错误隔离和数字原文丢失的情况。

```sh
moon test --frozen --target native --deny-warn drive_block_size_test.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDriveBlockSize$' .
```

## Offline exact drive capacity

[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)
describes raw capacity as a nullable integer in bytes. [GoFish v0.27.0 Drive](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L215-L217)
uses `*int`; the reference test runs on 64-bit Go. Both preserve the distinct
counts `9007199254740992`, `9007199254740993` and `9223372036854775807`
and reject overflow, decimal/exponent tokens and strings. GoFish maps missing
and null to nil and can represent a negative number. MoonRedfish distinguishes
missing and null, and keeps the existing nonnegative capacity rule in the
new exact accessor. The packaged consumer uses the already-fetched raw
resource because legacy `Drive` still rejects capacities above its safe
Double range; it also tests rejection after the original digits were lost.
Existing typed collections still use the legacy Drive contract.

```sh
moon test examples/inventory_snapshot/drive_capacity_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDriveCapacityBytesExact$' .
python3 tools/test_packaged_inventory.py
```

## Offline drive associated volumes

The in-memory GET for disk `disk` returns 1,048,576 bytes of capacity,
a 4,096-byte block, a capable bus speed of 22.5 Gbit/s and a negotiated
speed of 12 Gbit/s. Its `Links.Volumes` lists volumes `7`, `5` and `2`.
Volume `5` returns HTTP 404. MoonRedfish's `drive.volumes(client)` and GoFish
v0.27.0's `Drive.Volumes()` return `7` (RAID1) and `2` (RAID5) in that order.
Both report one failure keyed by the full URI for `5`. The fixtures record
GETs for the drive and all three advertised volumes. GoFish schedules the
volume requests concurrently. [GoFish Drive.Volumes](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/drive.go#L771-L775)

Both partial readers return no items, errors or volume requests when the
association is absent or empty, including a drive that advertises only its
storage subsystem. The MoonRedfish strict reader stops at the
404 before requesting `2`. Its no-association cases preserve field presence.
A repeated-link case checks that strictly reading a drive deduplicates the
link and that partial reading retains both entries. All responses are in memory.

磁盘容量、块大小和两种速率从同一份清单读取。三个声明的卷中，第二个返回 404。
两端都按原顺序返回首尾卷，并将 404 归到中间卷的完整 URI。缺失关联和空数组均未触发卷请求。

```sh
moon test --frozen --target native --deny-warn drive_volumes_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDrive(AssociatedVolumes|WithoutAssociatedVolumes)$' .
```

## Offline RAID volume drive roles

MoonRedfish and GoFish v0.27.0 read the same synthetic RAID5 volume. It lists
three current members in the order `m3, m1, m2` and two dedicated spares in
the order `s2, s1`. Every readable drive reports its capacity and a 4096-byte
block size. Two runs return HTTP 404 for one advertised drive each.

| Missing drive | Readable members | Readable dedicated spares | Sole failure |
| --- | --- | --- | --- |
| `m1` | `m3, m2` | `s2, s1` | Member `/redfish/v1/Drives/m1` |
| `s2` | `m3, m1, m2` | `s1` | Dedicated spare `/redfish/v1/Drives/s2` |

Both clients check the capacities and block sizes of the readable drives and
follow one drive's declared volume link back to the original RAID volume. The
strict MoonRedfish methods stop at the missing drive in its role and can
still read the healthy role. With either link array omitted or empty, both
clients issue zero GETs for that role. Responses come from the in-memory GET
fixtures. [GoFish Volume navigation](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/volume.go#L1018-L1026)

分别让一块成员盘和一块专用热备盘返回 404。两端均保留同角色中的其余盘及另一角色的清单，
按各盘读取容量和块大小，并从可读盘返回原卷。

```sh
moon test --frozen --target native --deny-warn volume_drives_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(DriveRoles|WithoutDriveRoles)$' .
```

## Offline RAID volume controllers

One RAID1 volume declares two member drives, one dedicated spare and three
controllers in the order `7, 5, 2`. Controller `5` returns HTTP 404.
MoonRedfish and GoFish v0.27.0 retain the two readable controllers in order.
The only failure is keyed by the URI for `5`. Both drive inventories remain
readable with their own capacities and block sizes. Missing or empty controller
links issue zero controller GETs. The strict MoonRedfish entry stops at `5`.
[GoFish Volume.Controllers](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/volume.go#L1013-L1016)

| Controller | Model | FirmwareVersion | Status.Health | Status.HealthRollup |
| --- | --- | --- | --- | --- |
| `7` | Demo-A | 2.4 | OK | Warning |
| `2` | Demo-B | 1.8 | Warning | Warning |

The [public inventory example](../INVENTORY.md) ran against the in-memory GET
fixture and printed the two drive roles, controller model, firmware and health,
and the URI of the 404. The MoonRedfish decoder also checks missing and null
strings. The pinned Go model uses strings for model and firmware.

```sh
moon test --frozen --target native --deny-warn volume_controllers_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(RAIDVolumeControllers|VolumeWithoutControllers)$' .
```

## Offline system memory inventory

The synthetic ComputerSystem advertises a two-page Memory collection.
The first page links DIMM B1 and a missing member. The second links DIMM A1.
MoonRedfish's strict `client.memory(system)` stops on the missing member's 404.
Its `system.system_info().memory(client)` and GoFish v0.27.0's
`ComputerSystem.Memory()` keep B1 (32768 MiB, OK) and A1 (16384 MiB, Warning)
in that order. The reported `OperatingSpeedMhz` values are 3200 and 2933.
Each partial result contains one 404 keyed by the missing DIMM's URI. Both
clients issue zero GETs for an unadvertised collection and one page GET for
an empty collection. [GoFish ComputerSystem.Memory](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/computersystem.go#L1483-L1489)

```sh
moon test --frozen --target native --deny-warn system_memory_collection_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSystemMemory(RetainsReadableDIMMs|EmptyOrUnadvertised)$' .
```

## Offline system CPU and DIMM inventory

Both clients start at the service root and follow its Systems collection to
`node-4`. The system advertises separate processor and memory collections.
The two processor pages list `7, 5, 2, gpu`, with three CPUs (24, 16 and
8 total cores) and a GPU. The DIMMs are at B1 (32768 MiB) and A1 (16384 MiB).
MoonRedfish and fixed GoFish v0.27.0 read the same three scenarios.

| Response | Readable CPU IDs, in order | Readable DIMM slots, in order | Sole failure under the system URI |
| --- | --- | --- | --- |
| All members available | 7, 5, 2 | B1, A1 | None |
| CPU 5 returns 404 | 7, 2 | B1, A1 | `Processors/5` |
| DIMM B returns 404 | 7, 5, 2 | A1 | `Memory/B` |

Both partial readers return the GPU as a processor. The user example selects
only reported CPUs. Each failure is keyed by its full member URI in the
corresponding result. MoonRedfish's strict processor reader stops on CPU 5
before fetching the remaining members. An absent processor link issues no
GET and an empty advertised collection requires just its page. All responses
come from memory. [GoFish ComputerSystem.Processors](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/computersystem.go#L1522-L1529)

```sh
moon test --frozen --target native --deny-warn system_processors_wbtest.mbt system_compute_example_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSystemCPUAndDIMMInventory$' .
```

## Offline chassis environmental sensors

MoonRedfish and GoFish v0.27.0 follow the root's Chassis link, its declared
`rack-4` member and the chassis's Sensors collection. The chassis reports
health `OK` and rollup `Warning`. The six synthetic sensors are returned in
the following order when all member GETs succeed.

| Sensor | ReadingType | Reading | ReadingUnits | Sensor health |
| --- | --- | --- | --- | --- |
| inlet | Temperature | 23.5 | Cel | OK |
| exhaust | Temperature | 31 | Cel | OK |
| fan | Rotational | 0 | {rev}/min | Warning |
| power | Power | 182.75 | W | OK |
| outlet | Temperature | null | Cel | omitted |
| board | Temperature | omitted | Cel | omitted |

When the exhaust GET returns HTTP 404, both partial readers retain the other
five members in order. The sole failure is keyed by
`/redfish/v1/Chassis/rack-4/Sensors/exhaust`. MoonRedfish preserves `Null`
and `Missing` readings. GoFish decodes both as nil. The strict MoonRedfish
reader stops at the exhaust sensor. With only the legacy Thermal link,
sensor navigation issues zero GETs. An advertised empty collection needs
one page GET. No fixture opens a listener. [GoFish Chassis.Sensors](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/chassis.go#L1054-L1060)

The [saved ambient sensor](../../tools/fixtures/power-cooling-locations.json)
reports 23.5 Cel at `2024-06-03T18:01:02.1200+05:45` with a reading range
of −40.5 to 85.75 Cel. Its recorded low and peak are 12 and 35 Cel, and its
lower and upper critical thresholds are 5 and 70 Cel. MoonRedfish and fixed
GoFish read the time and both range endpoints from the selected record.
They also read an accuracy of 0.25 Cel, a precision of three significant
digits and a basis of `Delta`. The fixture independently reports 4.5 in
the deprecated percentage-based `Accuracy` field.
MoonRedfish and fixed GoFish read 23.5 Cel directly alongside the reported
calibration offset of −0.75 Cel and last calibration time
`2024-05-17T09:08:07.0040-03:30`. The SDK preserves the calibrated reading
when only the offset changes or the timestamp is absent.
The same fixture reports equipment limits of −5.5 and 76.25 Cel, with adjusted
limits of −1.25 and 72.5 Cel. Both SDKs read the four reported endpoints
from the selected record. The MoonRedfish offline check also covers partial
records containing only some of those endpoints.
The same archive contains ten distinct readings across the Sensor v1.12.0
threshold keys. MoonRedfish and GoFish read all ten, including a lower fatal
threshold of zero. GoFish represents each entry as a value struct with a
pointer for the reading. MoonRedfish retains presence at the group, entry and
reading levels. The saved upper critical entry retains its 70 Cel reading with
`Disabled`, `PT1.250S` dwell, `PT2.500S` hysteresis duration and a −1.75 Cel
hysteresis offset. The separate lower user-critical entry reports `Decreasing`
and an explicit zero offset. The fixed GoFish comparison checks both entries.
The saved sampling values are `2.5` in the legacy numeric interval,
`PT0.750S` in the duration field and `PhysicalSensor` for the implementation.
MoonRedfish and the fixed GoFish reader return all three from the same record.
The same record reports a current reading of 23.5 Cel and an average of
21.75 Cel over `PT1M30.500S`, with the interval marked achieved. The GoFish
comparison reads only the selected sensor. MoonRedfish distinguishes an
explicitly incomplete interval from an omitted or null flag.
The sensor reports a historical peak of 35 Cel at `2024-06-03T12:00:00Z`
and a low of 12 Cel at `2024-06-03T06:01:02.0500-03:30`. Its averaging
interval has a narrower 19.25–25.75 Cel range. The SDK and GoFish preserve
the historical observation times as supplied in the archive.
Both read the interval extrema directly from `LowestIntervalReading` and
`PeakIntervalReading` and the last metrics reset time from `SensorResetTime`
(`2024-06-02T22:10:11.0400-03:30`). The archive example retains each field's
missing or null state even when historical values and times are present.

The saved `metered-energy` sensor reports 12.5 kW.h since the latest metrics
reset and a lifetime accumulation of 4832.75 kW.h. MoonRedfish and GoFish
read its original lifetime start timestamp `2023-01-17T06:07:08.0120-03:30`
and the separate reset time `2024-06-01T08:30:00Z`.
Both readers also obtain 15.625 kVAh of apparent energy and −9.375 kVARh
of reactive energy directly from this `EnergykWh` sensor.

The `input-power` sensor reports 80.4 W, 100.5 VA, 60.3 VAR and a power
factor of 0.8. MoonRedfish and GoFish read all four values directly from the
same saved resource. Both read the power sensor's legacy load of 32.5%,
estimated percent error of 1.75% and modern reading accuracy of 0.4 W.
The reported related-item count is 3 with one saved link. The GoFish
fixture records only the sensor read. MoonRedfish also preserves an omitted
or null annotation, while GoFish's plain integer defaults to zero.
Omission of the factor leaves it missing even when
both real and apparent power are present.
The same power sensor reports a phase angle of −36.875 degrees. A separate
`input-current` record reports 4.25 A, 3.75% total harmonic distortion and
a crest factor of 1.65. It reports `Line2ToNeutral` for the conductors and `AC`
for the monitored input voltage type. Its name is `Assignable current probe`, and the six asset identifiers belong to this same synthetic record. Its part and
spare part values are `00042-P` and `00042-S`, and its SKU is `0004207`.
Its user label is `Feed B`, and its physical context and sub-context are
`PowerSupply` and `Input`. Each GoFish comparison reads only its selected record.

The synthesized fan bank reports 37.5%, 1425.5 RPM and enabled true.
Both readers return the group's name and Warning health independently of
the sensor's OK health. The GoFish fixture records one read for the selected
sensor. MoonRedfish retains the declared member order without fetching
members and distinguishes explicit false, zero, null and omission. GoFish's
plain bool and embedded group cannot preserve every JSON presence state.

```sh
moon test --frozen --target native --deny-warn chassis_sensors_wbtest.mbt chassis_environment_example_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ChassisEnvironmentSensors|ChassisSensorsEmptyOrUnadvertised|SavedSensorReadingTimeAndRange|SavedSensorCalibration|SavedSensorOperatingLimits|SavedSensorThresholds|SavedSensorSampling|SavedSensorAveraging|SavedSensorHistoricalExtrema|SavedSensorLifetime|SavedSensorACPower|SavedSensorCurrentWaveform|SavedSensorPhysicalContext|SavedSensorAssetIdentifiers|SavedSensorGroupAndSpeed)$' .
```

## Offline service root system discovery

The service root advertises a `Systems` collection with two system URIs. The
first returns HTTP 404. MoonRedfish `client.list_systems(root)` and GoFish
`Service.Systems()` return the readable system and attribute the failure to
`/redfish/v1/Systems/unavailable`. MoonRedfish also checks service order over
two pages, the page limit, and strict discovery through `client.systems()`.
[DMTF ServiceRoot v1.20.0](https://redfish.dmtf.org/schemas/v1/ServiceRoot.v1_20_0.json) · [GoFish v0.27.0 Service.Systems](https://github.com/stmcginnis/gofish/blob/v0.27.0/serviceroot.go#L539-L545)

```sh
moon test --frozen --target native --deny-warn root_systems_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestRootSystemsRetainsReadableMember$' .
python3 tools/test_packaged_inventory.py
```

## Offline multi-chassis discovery

DMTF defines `ServiceRoot.Chassis` as a link to a Chassis collection.
MoonRedfish and GoFish v0.27.0 read two synthetic pages. The first advertised
member returns HTTP 404. Both partial readers return chassis B and A in that
order and record only the unavailable member's URI. Chassis B reports health
`OK` and an inlet temperature of 23.5 `Cel`.
[DMTF ServiceRoot v1.20.0](https://redfish.dmtf.org/schemas/v1/ServiceRoot.v1_20_0.json) · [GoFish Service.Chassis](https://github.com/stmcginnis/gofish/blob/v0.27.0/serviceroot.go#L395-L401)

An absent or null Chassis link produces zero collection GETs. An advertised
empty collection produces one GET and an empty result. A missing collection
reports the 404 at the collection URI. MoonRedfish also checks bounded
pagination and strict discovery through `client.chassis()`.

```sh
moon test --frozen --target native --deny-warn root_chassis_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^(TestChassisDiscoveryRetainsEnvironment|TestRootChassisCollectionAvailability)$' .
python3 tools/test_packaged_inventory.py
```

## Offline environmental event history

From a chassis or computer system advertised by the service root, follow
`LogServices`, then the readable service's `Entries` collection. On the same
synthetic inputs MoonRedfish and GoFish v0.27.0 both report the unavailable
service at its URI. A separate member 404 on the first entries page leaves
the warning and recovery records in service order across two pages. Their
`Created`, `Severity` and `Message` values match. [GoFish Chassis.LogServices](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/chassis.go#L987-L992) · [GoFish ComputerSystem.LogServices](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/computersystem.go#L1476-L1481) · [GoFish LogService.Entries](https://github.com/stmcginnis/gofish/blob/v0.27.0/schemas/logservice.go#L527-L532)

The MoonRedfish cases also cover the strict readers, the page limit, and
absent, null and empty collections. The packaged snapshot example prints
the synthetic messages alongside their chassis's inlet reading.

```sh
moon test --frozen --target native --deny-warn event_log_inventory_wbtest.mbt
go -C tools/gofish test -mod=readonly -count=1 -run '^TestEventLogInventory$' .
python3 tools/test_packaged_inventory.py
```

## Current addresses by physical port

The [DMTF EthernetInterface schema](https://redfish.dmtf.org/schemas/v1/EthernetInterface.v1_12_4.json)
defines the current address arrays. Each object's address and origin are described by
[IPAddresses](https://redfish.dmtf.org/schemas/v1/IPAddresses.v1_1_5.json).
In the in-memory GoFish v0.27.0 test, `Port.EthernetInterfaces()` returns two readable
interfaces in declared order and reports the missing interface URI in its collection
error. The populated interface retains the IPv4 address order and the IPv6 address and
origin. A separately configured static address appears only in the static list.

在同源内存夹具中，MoonRedfish 的硬件示例从机箱经网卡和物理端口取得接口，显示当前
IPv4/IPv6 地址与来源，并在发生错误的端口下报告接口 URI。可分别复现两端的只读结果。

```sh
moon test ethernet_addresses_test.mbt --frozen --target native --deny-warn
moon run examples/hardware --frozen --target native
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestPortInterfaceAddresses$' .)
```

## Drives associated with a PCIe function

The system fixture declares a PCIe device, its function collection and three drive
links on one function. Both clients return disk1 and disk0 in that order with the
reported capacities and block sizes, and attribute the middle 404 to its drive URI.
MoonRedfish also verifies that a missing function has its own failure entry and that
absent or empty drive links cause zero reads. The original strict function reader
raises the missing function's HTTP error. See the [DMTF PCIeFunction links](https://redfish.dmtf.org/schemas/v1/PCIeFunction.v1_7_0.json)
and [pinned GoFish implementation](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciefunction.go#L263-L266).

两端均使用内存夹具。从系统经设备和功能取得磁盘，中间成员返回 404 后，仍按声明顺序
得到其余两块盘。仓外示例还展示了如何用同一 URI 在卷清单中找到这两块盘。

```sh
moon test pcie_function_drives_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestPCIeFunctionDrives$' .)
python3 tools/test_packaged_inventory.py
```

## Firmware and software version inventory

The service root advertises UpdateService. The service advertises two independent
collections of SoftwareInventory resources. The [UpdateService schema](https://redfish.dmtf.org/schemas/v1/UpdateService.v1_17_0.json)
describes their membership. The [SoftwareInventory schema](https://redfish.dmtf.org/schemas/v1/SoftwareInventory.v1_13_0.json)
defines the version, status and top-level `RelatedItem` links.

For each collection, the in-memory reference test reads two pages and gets versions 2.8
and 1.4 in service order, with a separate 404 for the unavailable member. The
[pinned GoFish reader](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/updateservice.go)
and MoonRedfish agree on those records, their reported states and the failed URI.
GoFish's `RelatedItem()` resolves the controller in the fixture. MoonRedfish displays
the declared resource URI directly. Its optional SDK target reader is exercised below.

固件和软件集合分别测试了分页、版本、状态和逐 URI 报错。MoonRedfish 从已读条目
显示声明的关联 URI，原严格固件入口仍在成员返回 404 时抛错。

```sh
moon test version_inventory_wbtest.mbt --frozen --target native --deny-warn
moon run examples/version_inventory --frozen --target native
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestUpdateServiceVersionInventory$' .)
```

## Reported firmware size and protection

In the [saved inventory](../../tools/fixtures/firmware-related-items.json), entry A
reports 67,108,864 bytes, write protection, and no reset requirement. Entry B
reports zero bytes, write protection off, and a reset requirement. Both entries
have the same version. These calls read the saved properties without performing
a firmware operation.

The [GoFish v0.27.0 comparison](../../tools/gofish/version_inventory_test.go)
checks both records and exact integer values above 2⁵³ on a 64-bit target.
GoFish's omitted or null size decodes to a nil pointer; its two Boolean fields
default to false. The [MoonBit tests](../../version_inventory_wbtest.mbt) keep
omitted and null distinct for all three properties. Large byte counts require
the original JSON integer spelling when constructing an inventory in memory.

```sh
moon test version_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestFirmwareSizeAndProtection$' .)
```

## Reported additional software versions

Both entries in the [saved inventory](../../tools/fixtures/firmware-related-items.json)
report primary version `2.8`. Only A declares `AdditionalVersions`. Its six component
strings include a space-padded bootloader version and microcode `0007`. Its `Oem`
object contains a numeric build and an ordered array. The SDK exposes that JSON
without interpreting it as a version or formatting it as text.

The [GoFish v0.27.0 comparison](../../tools/gofish/version_inventory_test.go) reads
all six strings and the OEM payload. Its value struct defaults the strings to empty
when the parent is missing, null or empty. The [MoonBit tests](../../version_inventory_wbtest.mbt)
distinguish all three parent states and retain each nested field's own state.
Both implementations reject a numeric microcode in place of a string.

```sh
moon test version_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestReportedAdditionalVersions$' .)
```

## Reported firmware release date and type

In the [saved inventory](../../tools/fixtures/firmware-related-items.json), both entries
are version `2.8`. The active entry reports `Prototype` and
`2024-03-11T16:20:30.125+05:30`; the staged entry reports `Production` and
`2024-03-10T00:00:00Z`. Both SDKs return these strings verbatim. A date-like version
and enabled status alone leave the release fields unreported.

The [GoFish v0.27.0 test](../../tools/gofish/version_inventory_test.go) checks its
string zero values for missing and null input, plus explicit `Other` and an
unfamiliar classification. The [MoonBit test](../../version_inventory_wbtest.mbt)
also distinguishes missing, null and empty strings.

```sh
moon test version_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^(TestFirmwareRelatedItems|TestReportedFirmwareRelease)$' .)
```

## Reported firmware state and version scheme

The [saved inventory](../../tools/fixtures/firmware-related-items.json) has two entries
named `Platform firmware`, both at version `2.8`. Entry A reports active, unstaged
and `DotIntegerNotation`; entry B reports inactive, staged and `OEM`. The SDK
reads these declarations without contacting a target or parsing the version text.

[GoFish v0.27.0](../../tools/gofish/version_inventory_test.go) also accepts two true
flags together and retains an unfamiliar scheme string. Its scalar values default
to false or empty for absent and null input. The [MoonBit tests](../../version_inventory_wbtest.mbt)
distinguish both input states from reported false or an empty string. Target links,
an enabled status and version text alone leave these fields missing.

```sh
moon test version_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^(TestFirmwareRelatedItems|TestReportedFirmwareState)$' .)
```

## Firmware RelatedItem targets

In the [synthetic archive](../../tools/fixtures/firmware-related-items.json),
two firmware entries have the same name and version. Entry A declares a network
adapter, an unavailable adapter and a manager. GoFish v0.27.0 and MoonRedfish
return the readable adapter and manager in order and identify the missing URI
as a 404. Entry B has no `RelatedItem` and returns no targets. The adapter's
own Ports link is present in the archive and receives no request.

The [MoonBit test](../../version_inventory_wbtest.mbt) also checks repeated URIs
and zero requests for absent, null or empty declarations. The
[fixed GoFish test](../../tools/gofish/version_inventory_test.go) checks the
set of reads independently of request scheduling.

```sh
moon test version_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestFirmwareRelatedItems$' .)
```

## Reported power supply input

Both [Power v1.7.3](https://redfish.dmtf.org/schemas/v1/Power.v1_7_3.json) and [PowerSupply v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerSupply.v1_6_0.json) declare `PowerSupplyType`. The embedded supply's `LineInputVoltageType` describes a supported category. Its `LineInputVoltage` is the reported operating or configured value in volts. The standalone supply's `InputNominalVoltageType` describes the detected nominal category. The archive reader keeps those wire properties separate.

In the [synthetic archive](../../tools/fixtures/power-cooling-locations.json), legacy member 1 reports AC, ACMidLine and 0 V. Member 2 reports an explicit null supply type, FutureLineClass and 231.5 V. The standalone supply also named 2 reports ACorDC and AC200To240V. The GoFish v0.27.0 test reads the selected Power and PowerSupply records. GoFish decodes the null string as empty. MoonRedfish distinguishes omitted, null and reported text.

Both schemas name the ordered array `InputRanges`. In the [embedded GoFish view](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/power.go#L189-L230), each row declares its input type, voltage bounds (V), frequency bounds (Hz) and rated output (W). In the [standalone view](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersupply.go#L315-L325), each row declares a nominal voltage category and rated capacity (W). The fixture places the higher-voltage row first in both forms. Legacy member 1 has an empty list. Member 2 declares an AC row followed by a DC row. The DC row reports 0 Hz for its minimum, omits its maximum frequency and explicitly sets its wattage to null. GoFish returns nil pointers for the last two values. MoonRedfish preserves their separate availability states.

Power v1.5 added three read-only measurements to embedded supplies. Power v1.7 deprecated the enclosing `Power` resource in favor of `PowerSubsystem`. The three properties have no individual deprecation marker in v1.7.3. The archive's second member reports 500.5 W input, 400.25 W output and 92.5% measured efficiency, alongside 375.75 W average output (`LastPowerOutputWatts`) and 1400 W rated capacity (`PowerCapacityWatts`). Each SDK accessor reads the named property. GoFish uses float32 pointers for the two watt readings and a float64 pointer for efficiency. The comparison uses exactly representable readings. [DMTF Power v1.7.3](https://redfish.dmtf.org/schemas/v1/Power.v1_7_3.json) · [GoFish v0.27.0](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/power.go#L422-L504)

```sh
moon test power_supply_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReported(PowerSupplyInput(s|Ranges)|LegacyPowerMeasurements|LegacySupplyCounts)$' .
```

The GoFish `schemas.PowerSupply` embedded in `Power.PowerSupplies` declares
`RelatedItem@odata.count` and `Redundancy@odata.count` as Go integers. The
`TestReportedLegacySupplyCounts` case decodes saved JSON directly on a 64-bit
target. The reference gives zero for an absent or null annotation. MoonRedfish
retains both states and reads the original integer token in saved archives.

## Standalone power supply line properties

`LineInputStatus` (v1.3+) reports the condition of the incoming line. `OutputNominalVoltageType` (v1.5+) describes the single output of a power supply intended to feed other power infrastructure. A modular rectifier is one example. Both fields are nullable. The [saved rectifier](../../tools/fixtures/power-cooling-locations.json) reports Normal, a detected AC200To240V input and a DC48V output. Supply 2 declares three output rails and omits both line properties. Fixed GoFish uses string-backed enum types, which preserve future spellings and return empty strings for omitted fields. MoonRedfish preserves missing and null independently. [DMTF PowerSupply v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerSupply.v1_6_0.json) · [GoFish v0.27.0](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersupply.go#L80-L132)

```sh
moon test power_supply_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStandaloneSupplyLineProperties$' .
```

## Power supply input phase readings

PowerSupplyMetrics v1.2.0 introduces four input current excerpts in amperes and six input voltage excerpts in volts. The voltage keys identify both conductors. GoFish v0.27.0 uses `CurrentSensors` and `VoltageSensors` for these groups. Its value structs collapse missing and null excerpts. MoonRedfish preserves both states, an excerpt without a reading, a null reading, and a reported zero. A `DataSourceUri` is available as recorded text. [DMTF PowerSupplyMetrics v1.2.0](https://redfish.dmtf.org/schemas/v1/PowerSupplyMetrics.v1_2_0.json)

The same schema defines `PolyPhasePowerWatts` and `PolyPhaseEnergykWh` as six named pairs each. Their `Reading` values carry watts and kilowatt-hours respectively. In the saved sample, Line1–Neutral reports 0 W and 14.5 kWh from separate sensors. Line1–Line2 reports 247.5 W and 0 kWh. Its energy excerpt also contains a distinct lifetime value. The reader uses each pair's own `Reading` independently of lifetime, supply-wide and output rail measurements.

In the same archive the input and output report 931.5 VA and 70.25 VA respectively. Output rail index 0 reports 4.5 VA alongside a null watt reading. The Line3–Neutral input pair reports 24 VA with null watts. For the Line1–Line2 pair, period energy is 0 kWh and sensor lifetime energy is 704.5 kWh. The supply-wide energy excerpt separately reports 1500.25 and 4123.5 kWh. GoFish exposes `SensorPowerExcerpt.ApparentVA` and `SensorEnergykWhExcerpt.LifetimeReading` as `*float64`. MoonRedfish retains missing, explicit null and numeric zero for these properties. [DMTF Sensor v1.12.0](https://redfish.dmtf.org/schemas/v1/Sensor.v1_12_0.json) · [GoFish v0.27.0 excerpt types](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/sensor.go#L805-L835)

The saved PSU reports 0 A on Line1, 400.25 V between Line1 and Line2, and 231.5 V between Line1 and Neutral. The fixture puts the keys in a different order from the display. GoFish reads only the selected supply and its declared metrics record.

```sh
moon test power_supply_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerSupplyInputPhases$' .
```

## Power supply output rail indices

A standalone supply declares each output rail's nominal voltage and physical context. Producers order the rails by ascending nominal voltage. The associated current, power and voltage excerpts use those same array positions. The reader preserves the order in the archive, including unavailable slots and unmatched tails. [PowerSupply v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerSupply.v1_6_0.json) · [PowerSupplyMetrics v1.1.2](https://redfish.dmtf.org/schemas/v1/PowerSupplyMetrics.v1_1_2.json)

The [fixture](../../tools/fixtures/power-cooling-locations.json) has three rail descriptions, two current slots, four power slots and three voltage slots. Index 1 reports 5 V nominal, 0 A, 8.5 W and 5.1 V measured. Index 3 has only the 1.75 W reading. The PSU reports 62.75 W total independently. The GoFish test reads the PSU and its advertised telemetry URI. Its value-struct slices preserve indices and yield a nil reading for either a null excerpt or an omitted reading. MoonRedfish also keeps the raw null excerpt distinguishable from an object with an omitted or null reading. [GoFish supply](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersupply.go#L128-L132) · [GoFish metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersupplymetrics.go#L93-L119)

```sh
moon test power_supply_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerSupplyOutputRailIndices$' .
```

## Declared power supply efficiency ratings

The standalone supply's `EfficiencyRatings` array pairs `LoadPercent` with the rated `EfficiencyPercent` at that load. Both values are percentages and either property can be null. A null row keeps its position. The SDK presents the points in declaration order. The embedded supply's measured `EfficiencyPercent` has a separate accessor. [DMTF PowerSupply v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerSupply.v1_6_0.json) · [GoFish v0.27.0](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersupply.go#L305-L313)

The [saved fixture](../../tools/fixtures/power-cooling-locations.json) places the 75.5% load point (93.25% rated efficiency) before a null row and the 25% load point (88.75%). Separate sparse rows exercise zero load, null efficiency and omitted load. GoFish decodes a null row into a value struct with two nil pointers. MoonRedfish exposes the null row directly.

```sh
moon test power_supply_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDeclaredSupplyEfficiencyRatings$' .
```

## Power supply firmware and hot-plug capability

Both [Power v1.7.3](https://redfish.dmtf.org/schemas/v1/Power.v1_7_3.json) and [PowerSupply v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerSupply.v1_6_0.json) define `FirmwareVersion` as manufacturer-provided text and `HotPluggable` as a reported capability. The standalone supply's `Version` describes the hardware. Both forms also declare the manufacturer's replacement part number in `SparePartNumber`. The archive example displays it alongside the current `PartNumber`. Only the standalone form declares the hardware `Version`.

In the [saved fixture](../../tools/fixtures/power-cooling-locations.json), embedded member 2 reports `" 001.07-B "` and false. Standalone supply 2 reports `"002.00+R3"` and true, hardware revision `"HW-03"`, current part `"00042-A"` and spare `" 00918-B "`. Embedded member 2 reports current part `"00042-L"` and spare `"00093-R"`. Supply 1 has a hardware version, omits its firmware version and reports a null capability. GoFish v0.27.0 uses plain strings and booleans, so omitted and null values decode to their Go zero values. MoonRedfish preserves field availability and the original text.

```sh
moon test power_supply_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedSupplyServiceFields$' .
```

## Modern chassis power supply inventory

The chassis advertises a power subsystem with a paginated supply collection.
Each supply reports its own health and rated output capacity in watts.
[DMTF PowerSubsystem v1.1.3](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/PowerSubsystem.v1_1_3.json)
and [PowerSupply v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerSupply.v1_6_0.json).

In both in-memory tests B (1600 W, OK) and A (750.5 W, Warning) survive a middle
member 404 in declaration order. The failure identifies the missing supply URI.
The [GoFish v0.27.0 subsystem reader](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersubsystem.go#L141-L146)
returns `PowerSupply` records. MoonRedfish reuses its existing `PowerSupply` fields.
The strict reader raises the member error. The partial reader makes zero requests
for an absent or null collection link and reads only the page for an empty collection.

两端均保留了顺序、额定瓦数、健康状态及中间成员的 404 归属。仓外用户可以从服务根
经机箱找到这两台可读电源。夹具完全存于内存。

```sh
moon test power_supply_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestChassisPowerSupplyInventory$' .)
python3 tools/test_packaged_inventory.py
```

## Reported sensor and manager locations

The [saved inventory test](../../sensor_manager_locations_test.mbt) distinguishes
a chassis label, a sensor on a board edge and a manager in a rear tray. A second
sensor is associated with the labelled sensor and is the origin of a log entry.
A second manager declares the labelled chassis as its physical enclosure. Both
omit their own service locations. Explicit null, an empty object and an empty
service label are covered separately.

The [pinned GoFish v0.27.0 comparison](../../tools/gofish/sensor_manager_locations_test.go)
reads the same four sensor and manager records using the public SDK. Inspecting
their locations requires no additional GET. GoFish's omitted location strings
have zero values; MoonRedfish preserves `Missing`.

```sh
moon test sensor_manager_locations_test.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off go test -run '^TestReportedSensorAndManagerLocations$' -count=1 .)
```

## Reported chassis and network adapter locations

The [public SDK test](../../chassis_adapter_locations_test.mbt) lists two adapters
from a saved chassis. The enclosure reports `RACK-4` in `Room 4`. Adapter A
reports the space-padded label ` NIC A ` on the rear riser. Adapter B reports a
controller location but omits its own. Replaying the chassis without its location
leaves A's result intact. Both accessors preserve null, a declared empty object,
and an explicitly empty service label.

The [GoFish v0.27.0 test](../../tools/gofish/chassis_adapter_locations_test.go)
decodes the chassis, adapter and embedded controller separately. Its location
strings default to empty when the field is absent. MoonRedfish retains `Missing`.

The [saved rack-mount chassis](../../tools/fixtures/power-cooling-locations.json)
reports a 65.75 × 438.25 × 610.5 mm enclosure (height × width × depth),
17.125 kg, and a separate height of 1.5 rack units. Both SDKs read these
five values from the chassis itself. GoFish uses optional floating-point
fields. MoonRedfish distinguishes an omitted value, an explicit null and
a reported zero. [DMTF Chassis v1.28.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_28_0.json)

In the same archive the rack reports 42.5 usable rack units, 884.5 mm of
mounting depth, `EIA_310_Telco` mounting width and `EIA_310` rack units.
Its 1100 mm external depth and the sled's 1.5-unit height are independent
measurements. The GoFish comparison reads only the rack. MoonRedfish retains
unknown conventions and distinguishes omitted, null and zero values.
The synthetic sled reports SKU `0007-SKU`, part number `0014-PN`, spare
part number `0009-SP` and hardware version `003-Rev.B`. Both readers preserve
these strings. The GoFish comparison reads only the sled. The package archive
test checks that SKU, spare part number and hardware version stay out of the
ordinary text and JSON reports.
The sled also reports `Replaceable: true`, `HotPluggable: true` and
`ReadyToRemove: false`. The GoFish test reads only the sled and checks the
original JSON for the explicit false value because its Go bool defaults to
false when omitted. The MoonRedfish test distinguishes null and omission
independently for all three fields.

```sh
moon test chassis_adapter_locations_test.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off go test -run '^Test(ReportedChassisAndAdapterLocations|SavedChassisDimensions|SavedRackMountSpace|SavedChassisPartIdentifiers|SavedChassisReplacementFlags|SavedChassisEquipmentNames|SavedLocatorIndicators)$' -count=1 .)
```

The same synthetic chassis reports two ordered name lists for its external power
sources and heating or cooling equipment. `TestSavedChassisEquipmentNames` checks
them against GoFish v0.27.0 with one saved chassis read. Its Go string slices
decode a null slot as an empty string and a missing or null array as nil.
MoonRedfish retains the null slots and distinguishes a missing array from null.

GoFish v0.27.0 exposes `Chassis.LocationIndicatorActive` as a boolean pointer,
`Chassis.IndicatorLED` as a string enum (deprecated in Chassis v1.14.0), and
`Fan.LocationIndicatorActive` as a Go boolean. `TestSavedLocatorIndicators`
decodes saved JSON with an explicit false and `Blinking`, and a second record
with only a future enum value. The standalone fan reader preserves missing
and null, where the Go boolean defaults to false.

## Supermicro chassis identifiers

GoFish v0.27.0 `oem/smc.FromChassis` reads `BoardID`, `BoardSerialNumber` and
`GUID` from the saved `Oem.Supermicro` object. DMTF Chassis v1.28.0 supplies the
OEM extension point. The synthetic comparison exercises distinct standard and OEM
identifiers, a different OEM object, and a partially populated extension.
MoonRedfish preserves empty strings, explicit nulls and omissions. GoFish decodes
all three as the empty Go string.

```sh
moon test chassis_adapter_locations_test.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off go test -run '^TestSavedSupermicroChassisIdentifiers$' -count=1 .)
```

## System memory domains

GoFish v0.27.0 reads the top-level `ComputerSystem.MemoryDomains` collection
and exposes a domain's reported size as an optional integer in MiB. In the
[saved inventory](../../tools/fixtures/system-memory-domains.json), the system
declares two pages. A missing member between domains B and A yields a 404 under
that URI. Both SDKs retain B (65536 MiB) and A (0 MiB) in order. The request
trace covers the declared pages and members only. A second system advertises
DIMMs and omits `MemoryDomains`; asking for its domains issues no target reads.
[GoFish ComputerSystem](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/computersystem.go#L1491-L1497)
· [GoFish MemoryDomain](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorydomain.go#L44-L49)

```sh
moon test memory_domain_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestSystemMemoryDomains$' .)
```

## Memory chunks declared by a domain

In the [saved inventory](../../tools/fixtures/system-memory-domains.json), domain B
advertises a two-page `MemoryChunks` collection. Both SDKs retain `high` and
`low` in order and record a 404 for `offline`. Only `high` reports
`MemoryChunkSizeMiB` (4096). The 1024 MiB in an interleave entry on `low`
belongs to that entry. The chunk size stays unreported, and its linked DIMM
receives no request. Domain A omits the collection and causes no target reads.
[GoFish MemoryDomain.MemoryChunks](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorydomain.go#L140-L146)
· [GoFish MemoryChunkSizeMiB](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorychunks.go#L79-L80)

```sh
moon test memory_domain_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^Test(SystemMemoryDomains|DomainMemoryChunks)$' .)
```

## Reported memory domain and chunk status

In the [saved inventory](../../tools/fixtures/system-memory-domains.json), domain B
reports `State=Enabled`, `Health=OK` and `HealthRollup=Warning`. Its `high` chunk
reports `State=Disabled` and `Health=Critical` and omits its rollup. Chunk `low`
reports a sparing flag and links to DIMMs but omits `Status`. Its status stays
`Missing`. Domain A's explicit null status stays `Null`. The pinned GoFish
status struct has empty strings for unreported state and health fields in these
records. [GoFish MemoryDomain](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorydomain.go#L63-L66)
· [GoFish MemoryChunks](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorychunks.go#L94-L97)

```sh
moon test memory_domain_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^Test(SystemMemoryDomains|DomainMemoryChunks)$' .)
```

## Memory domain capabilities and chunk flags

In the [saved inventory](../../tools/fixtures/system-memory-domains.json), domain B
reports `AllowsMirroring=true` and `AllowsSparing=true`. Chunk `high` reports
`IsMirrorEnabled=false` and omits `IsSpare`. Chunk `low` omits
`IsMirrorEnabled` and reports `IsSpare=false`. The MoonBit SDK preserves both
omissions. Domain A reports mirroring support as false and sparing support as null.
These reads use only the saved resource fields and apply no creation defaults.

GoFish v0.27.0 exposes all four properties as plain booleans. On fresh records
its decoded false values include explicit false, omitted and null properties.
[GoFish domain capabilities](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorydomain.go#L23-L32)
· [GoFish chunk flags](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorychunks.go#L69-L73)

```sh
moon test memory_domain_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^Test(SystemMemoryDomains|DomainMemoryChunks)$' .)
```

## Reported memory chunk media location

In the [saved inventory](../../tools/fixtures/system-memory-domains.json), chunk
`high` reports `Remote`. Chunk `low` references two DIMMs under the same system
and omits `MediaLocation`. Its location stays unreported. The fixture's request
trace includes no DIMM reads.

The pinned GoFish decoder and MoonRedfish preserve `Local`, `Remote`, `Mixed`,
unknown strings, empty strings and whitespace. For omitted and null properties,
GoFish returns its string zero value and MoonRedfish retains `Missing` and
`Null`. [GoFish MediaLocation](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorychunks.go#L25-L36)

```sh
moon test memory_domain_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^Test(ChunkMediaLocation|DomainMemoryChunks)$' .)
```

## Saved memory chunk interleave entries

The [saved chunk](../../tools/fixtures/system-memory-domains.json) declares DIMM 2
with a 2048 MiB region, then DIMM 1 with a 1024 MiB region. The public SDK
returns both declarations in order, including DIMM 2 whose resource body is
absent from the archive. The chunk's own size remains unreported. The
[GoFish comparison](../../tools/gofish/system_memory_domains_test.go) reads
the typed `InterleaveSets[].SizeMiB` and applies GoFish's `Link` decoder to the
`Memory` declarations in the saved payload. Its sole request reads the chunk.
[GoFish interleave decoding and navigation](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memorychunks.go#L178-L220)

```sh
moon test memory_domain_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestChunkInterleaveSets$' .)
```

## Processors declared by a DIMM

GoFish v0.27.0 decodes `Memory.Links.Processors` and reads each declared URI as
a processor. The [synthetic inventory](../../tools/fixtures/dimm-processors.json)
has two DIMMs in the same system with the same reported socket number. DIMM B
declares processors 2, 5 and 7 in that order. When 5 is unavailable, 2 and 7
remain in order and the failure identifies the URI for 5. DIMM A has no processor
links and issues no target reads. The system also lists a GPU outside B's
declaration. [GoFish Memory](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memory.go#L923-L926)

```sh
moon test system_processors_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestDIMMProcessors$' .)
```

## Offload processors declared by a network adapter

GoFish v0.27.0 reads the adapter's top-level `Processors` collection. In the
[shared DIMM and adapter inventory](../../tools/fixtures/dimm-processors.json),
the adapter advertises `Offload`. Page one declares Z and M, and page two
declares A. Both SDKs retain Z and A in order and record a 404 for M. A second
adapter reports the same controller firmware but omits the collection and
issues no processor reads. The system and DIMM have separate CPU declarations.
[GoFish NetworkAdapter.Processors](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/networkadapter.go#L273-L278)

```sh
moon test system_processors_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^Test(DIMM|NetworkAdapter)Processors$' .)
```

## DIMM rank count and widths

The [saved DIMMs](../../tools/fixtures/dimm-processors.json) report different
combinations of `RankCount`, `DataWidthBits` and `BusWidthBits`. DIMM B reports
2 ranks, 64 data bits and 72 bus bits. DIMM A reports 0 ranks and 64 bus bits
with an explicit null data width. GoFish v0.27.0 decodes that null as nil.
MoonRedfish preserves `Null` and distinguishes it from an omitted property.
Each accessor reads just its named integer. [GoFish Memory](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memory.go)

```sh
moon test memory_measurements_test.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestDIMM(RanksAndWidths|MemoryLocation)$' .)
```

## DIMM connection coordinates

In the [saved inventory](../../tools/fixtures/dimm-processors.json), DIMM B reports
socket 7, memory controller 0, channel 2 and slot 3. DIMM A reports socket 7 and
slot 1, omits the controller and sets the channel to null. Its service label
mentions controller 4 and channel 9. Those numbers stay in the label.

GoFish v0.27.0 returns nil for both the absent controller and null channel.
MoonRedfish retains `Missing` and `Null` separately. The pinned GoFish decoder
also accepts a quoted channel number. The MoonRedfish accessor requires a
JSON integer. [GoFish MemoryLocation](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memory.go#L989-L1023)

```sh
moon test memory_measurements_test.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestDIMMMemoryLocation$' .)
```

## Reported DIMM and processor locations

The [system inventory fixture](../../system_processors_wbtest.mbt) walks one tagged
system's CPU and DIMM collections. CPU 7 has socket `Socket 7` and a space-padded
service label on the rear board. DIMM B reports locator `DIMM B1`, topology slot 3,
and service label `B blue` on the front riser. CPU 5 and DIMM A have socket or slot
information and omit `Location`. Reading any of the four typed locations performs
no further requests.

The [GoFish v0.27.0 comparison](../../tools/gofish/system_processors_test.go) decodes
the same records via `ComputerSystem.Processors()` and `ComputerSystem.Memory()`.
Its location strings default to empty for omitted fields. MoonRedfish retains
`Missing`, explicit `Null`, an empty object and reported empty strings.

```sh
moon test system_processors_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off go test -run '^TestSystemCPUAndDIMMInventory$' -count=1 .)
```

## Reported power supply and fan locations

The [saved inventory](../../tools/fixtures/power-cooling-locations.json) has a labelled chassis, two standalone supplies, two standalone fans and their legacy counterparts. The first supply reports an empty bay (`State: Absent`) with a space-padded label and a rear cage context. The first fan reports a front tray. The legacy members declare their own locations. Missing component data stays missing even on a labelled chassis.

GoFish v0.27.0 decodes the two strings on `PowerSupplyUnit`, `Fan`, `Power.PowerSupplies` and `Thermal.Fans`. Its value fields yield empty strings for omitted or null input. MoonRedfish's `Field` preserves an omitted location, explicit null, an empty object and an explicitly empty string independently.

```sh
moon test power_cooling_locations_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off go test -run '^TestReportedPowerSupplyAndFanLocations$' -count=1 .)
```

## Modern chassis fan inventory

Follow the chassis's declared thermal subsystem and its `Fans` collection.
Each modern fan's `SpeedPercent.Reading` reports speed as a percentage, while
`RatedSpeedRPM` describes its rated maximum rotational speed. The example
displays the reported percentage and the fan's own `Status.Health`.
[DMTF ThermalSubsystem v1.5.0](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/ThermalSubsystem.v1_5_0.json) ·
[DMTF Fan v1.6.0](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/Fan.v1_6_0.json)

The [saved two-rotor fan](../../tools/fixtures/power-cooling-locations.json)
reports rated maxima of 6000 and 4000 RPM. Its secondary excerpt contains
25.3125% and 1012.5 RPM, and its total power reading is 18.75 W. GoFish's
standalone Fan reader and the MoonRedfish archive example read the selected
resource only. The MoonBit tests also omit each secondary measurement in
turn to check that the other value stays independent.
The same modern fan declares separate manufacturer, model, installed part,
spare part and serial strings. The fixed GoFish check reads only this
record. MoonRedfish preserves empty strings, null and omission independently;
GoFish uses plain strings. The opt-in demo displays the bundled synthetic
identifiers. The ordinary fan and default examples keep their existing output.
The properties demo selects that same 80 mm fan and reads its reported
`SystemBoard` context, independently replaceable flag (true), and hot-plug
flag (false). The GoFish comparison confirms explicit false in the saved
body, since its plain bool also defaults to false when the key is omitted.
The SDK retains null and omission separately.

Across two pages, the GoFish and packaged MoonRedfish fixtures retain B (42.5%, OK)
and A (0%, Warning) around an unavailable fan and return the 404 at its declared URI.
GoFish v0.27.0 returns `[]*ThermalFan` from `ThermalSubsystem.Fans()`. The fixture
checks membership and status on those records, then decodes `Fan.SpeedPercent`
from the same response bodies.
The MoonRedfish reader also preserves an explicitly null reading and an absent
speed excerpt, and its read trace ends at the declared members.
[GoFish subsystem reader](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalsubsystem.go#L149-L154) ·
[GoFish modern fan](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/fan.go#L101-L108)

In GoFish v0.28.0, `ThermalSubsystem.Fans()` returns `[]*Fan`. [Upstream PR #588](https://github.com/stmcginnis/gofish/pull/588)

```sh
moon test fan_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^Test(ChassisFanInventory|SavedFanRotorAndPower|SavedFanAssetIdentifiers|SavedFanProperties)$' .)
python3 tools/test_packaged_inventory.py
```

## Reported fan full-speed override

[DMTF ThermalSubsystem v1.5.0](https://redfish.dmtf.org/schemas/v1/ThermalSubsystem.v1_5_0.json) introduces `FansFullSpeedOverrideEnable` as a nullable boolean configuration setting. In the [saved subsystem](../../tools/fixtures/power-cooling-locations.json) it is true while subsystem health is Warning. The [offline hardware example](../../examples/hardware/main.mbt) reads the setting from the subsystem body without requesting fans or speed measurements. MoonRedfish represents the four input cases as missing, null, false and true. GoFish v0.27.0 decodes the first three as false and the last as true.

```sh
moon test fan_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestThermalSubsystem(FanOverridePresence|ConnectorReports)$' .
```

## Thermal subsystem health and coolant connector groups

[DMTF ThermalSubsystem v1.5.0](https://redfish.dmtf.org/schemas/v1/ThermalSubsystem.v1_5_0.json) defines subsystem `Status` and the embedded `CoolantConnectorRedundancy` groups added in v1.3.0. In the [saved rack](../../tools/fixtures/power-cooling-locations.json), the chassis reports OK, the subsystem reports Warning with a Critical rollup, and the Exhaust fan group reports OK. The Supply connector group reports Critical and declares B followed by A. B's saved record reports OK and A was never captured. Reserve declares an empty member list and a null status. The SDK reads only the chassis and its advertised subsystem. Incomplete archive tests distinguish omitted properties, explicit nulls and empty arrays.

GoFish v0.27.0 exposes subsystem and group status directly. Its group members are private, so the test inspects the retained body with the pinned GoFish link decoder to check declaration order without resolving members.

```sh
moon test fan_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestThermalSubsystemConnectorReports$' .
```

## Declared fan redundancy groups

`ThermalSubsystem.FanRedundancy` embeds groups. Each group's
`RedundancyGroup` identifies its members by URI and `Status` describes
the group itself. GoFish exposes the group name and status. Its member
navigation performs reads, so the comparison uses GoFish's link decoder on
the subsystem's retained JSON to inspect the declarations locally.
[DMTF ThermalSubsystem](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/ThermalSubsystem.v1_5_0.json) ·
[DMTF Redundancy](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/Redundancy.v1_7_0.json) ·
[GoFish v0.27.0 groups](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/redundancy.go#L172-L258)

The packaged consumer joins the Exhaust group's declared URIs to paginated fan
results. In declaration order it displays A (Warning), the unreadable member
(HTTP 404), then B (OK). The group reports OK. The Intake group declares C, which the fan collection
did not return. Each association uses data already read.

GoFish decodes an absent or null `FanRedundancy` as a nil slice and an empty
array as a non-nil, empty slice. MoonRedfish preserves absence, explicit null
and empty arrays for both groups and member links. This describes the inventory
decoder's treatment of incomplete data. The DMTF group schema requires a
`RedundancyGroup` array.

```sh
moon test fan_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^(TestChassisFanInventory|TestFanRedundancyPresence)$' .)
python3 tools/test_packaged_inventory.py
```

## Declared power supply redundancy groups

PowerSubsystem embeds the same RedundantGroup structure used for fans. Its
member links identify power supplies. GoFish v0.27.0 exposes the group name
and status. The reference test inspects the same response body with the GoFish
link decoder to read member URIs locally.
[DMTF PowerSubsystem v1.1.3](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/PowerSubsystem.v1_1_3.json) ·
[DMTF Redundancy v1.7.0](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/Redundancy.v1_7_0.json) ·
[GoFish PowerSubsystem](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersubsystem.go#L42-L47)

The Main group reports OK. In declaration order the packaged consumer shows
A (Warning), a member with HTTP 404, B (OK) and C (declared only by the group).
It matches these URIs against a single power supply inventory. The native test
checks every read, including pagination, and distinguishes missing, null and
empty group and member arrays. In GoFish an absent or null group list decodes
to a nil slice, while an explicit empty list yields a non-nil empty slice.

```sh
moon test power_supply_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^(TestChassisPowerSupplyInventory|TestPowerSupplyRedundancyPresence)$' .)
python3 tools/test_packaged_inventory.py
```

## Physical chassis by system

ComputerSystem declares its physical containers in the `Links.Chassis` array.
GoFish's `Chassis()` reads the referenced chassis and returns them in declaration
order. MoonRedfish's `SystemInfo::chassis_links` returns the declared URIs
locally so that the caller can reuse a chassis inventory it already collected.
[DMTF ComputerSystem v1.27.0](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/ComputerSystem.v1_27_0.json) ·
[GoFish v0.27.0](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/computersystem.go#L1368-L1371)

The two systems declare rack and shared, then bay and shared, respectively. The
packaged consumer reads bay, shared and rack in collection order. It shows the
bay supply under peer, the rack supply warning under node, and both systems on
the shared chassis. The native test records one read of each advertised chassis,
including a chassis returning 404. The GoFish test checks both systems' links
and zero reads when links are absent or empty.

```sh
moon test system_chassis_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestSystem(ChassisLinks|WithoutChassisLinks)$' .)
python3 tools/test_packaged_inventory.py
```

## Historical log entry origins

DMTF defines `Links.OriginOfCondition` as a reference to the resource that
caused the entry. GoFish decodes that reference with its `Link` type and
retains it privately. Its navigation helper fetches a nonempty target. The
in-memory comparison reads each log entry, inspects its retained response with
the GoFish link decoder, and checks the typed availability flag. Only the entry
URI appears in the request trace. MoonRedfish exposes the declaration locally.
[DMTF LogEntry v1.21.0](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/LogEntry.v1_21_0.json) ·
[GoFish v0.27.0](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/logentry.go#L649-L705)

The packaged consumer checks six synthetic entries by entry URI. They cover a
readable rack sensor, a shared sensor declared through two hosts' chassis links,
a fan URI with a snapshot 404, an origin explicitly reported unavailable, an
origin outside the collected inventory and an entry with no origin. One bay
log points to equipment on the shared chassis. Matching uses exact component URIs
and the hosts' declarations from the completed inventory.

```sh
moon test log_entry_origin_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestLogEntryOriginMetadata$' .)
python3 tools/test_packaged_inventory.py
```

## Historical log relationships

DMTF permits links to entries in the same or another log service and recommends
a link from a resolution record to the initial condition. A service can report
`Resolved` as true, false or null, or omit the property. DMTF recommends ignoring
it for an OK entry. GoFish v0.27.0 saves the link targets privately and its
navigation method reads them. Its boolean field decodes omission and null as
false. The Go comparison checks the typed flag and decodes the declarations
from the saved JSON through the same GoFish link type.
[DMTF LogEntry v1.21.0](https://redfish.dmtf.org/schemas/v1/LogEntry.v1_21_0.json) ·
[GoFish v0.27.0 LogEntry](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/logentry.go#L583-L714)

The SDK exposes the two properties independently. The packaged consumer matches
a bay record to a later-collected rack log service, then its second-page entry
to a first-page warning. It distinguishes a previously returned 404 from a target
outside the snapshot. The native request trace contains two collection pages and
three advertised members, each read once.

```sh
moon test log_entry_history_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestLogEntryHistoryMetadata$' .)
python3 tools/test_packaged_inventory.py
```

## Log entry event time and resolution text

GoFish v0.27.0 decodes `Created`, `EventTimestamp` and `Resolution` as independent
strings. The synthetic warning has an occurrence time with a fractional second and
a UTC offset, a later creation time, and two lines of advice with surrounding spaces.
Both SDKs retain those strings. A later entry with only `Created` and `Resolved`
supplies neither event time nor advice. GoFish returns the empty string for
omitted, null and empty properties. MoonRedfish distinguishes all three with `Field`.
[GoFish LogEntry source](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/logentry.go)

```sh
moon test event_log_inventory_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestLogEntryEventTimestampAndResolution$' .)
```

## SEL log entry sensor fields

GoFish v0.27.0 decodes `SensorNumber` into `*int` and `SensorType` into a
string-backed enum. Two synthetic SEL entries share a message ID. One reports
sensor 0 of type `Fan`, the other sensor 37 of type `Power Supply / Converter`.
The comparison also covers an entry with only a fan-related message ID and
two entries that explicitly set one sensor field to null. GoFish returns nil
for an omitted or null number and the empty string for an omitted or null type.
MoonRedfish exposes the reported integer as `Int64`, preserves the type text,
and distinguishes missing and null for both fields.
[GoFish LogEntry source](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/logentry.go#L592-L599)

```sh
moon test log_entry_sensor_test.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestLogEntrySELSensorFields$' .)
```

## Log entry event identifiers

GoFish v0.27.0 decodes `EventId` as a string and `EventGroupId` as an optional
integer. Its system and chassis log collection tests retain two entries on
different pages with the same event ID and group zero. The MoonRedfish SDK test
also checks separate entries sharing just one identifier and preserves their URI
order. GoFish decodes an absent or null ID to the empty string and an absent or
null group to nil. MoonRedfish preserves each field's presence with `Field`.
[GoFish LogEntry source](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/logentry.go#L412-L424)

```sh
moon test log_entry_identifiers_test.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^(TestLogEntryEventIDPresence|TestEventLogInventory)$' .)
```

## Log entry code and event type

GoFish v0.27.0 decodes `EntryCode` and `EventType` as separate string-backed
enums. The synthetic SEL record reports `Upper Critical - going high`; the
legacy event record reports `StatusChange`. Both decoders preserve unlisted
strings and leave absent properties unpopulated when given only the category,
severity and message ID. GoFish yields the empty string for omission or null.
MoonRedfish distinguishes those cases from a reported empty string.
[GoFish LogEntry](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/logentry.go#L402-L437)

```sh
moon test extended_test.mbt --filter 'log entry code and event type*' --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestLogEntryReportedCodeAndType$' .)
```

## SEL generator identifiers

DMTF LogEntry v1.21.0 identifies `GeneratorId` as a read-only SEL property
introduced in v1.5.0. It accepts null or a string with a `0x` or `0X` prefix and
four hex digits. GoFish v0.27.0 decodes the string as supplied. Its zero value
for an absent or null property is the empty string. MoonRedfish retains absence
and null independently. [DMTF schema](https://redfish.dmtf.org/schemas/v1/LogEntry.v1_21_0.json) · [GoFish source](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/logentry.go#L448-L452)

The saved inventory returns both sensor-zero records in collection order. The
first reports `0X002a` and the outlet sensor URI. The second reports `0x00B4`
and the inlet URI. The tests also read records that supply only one of these
properties. The GoFish comparison inspects the declared link in the saved JSON.

```sh
moon test log_entry_sensor_test.mbt --filter 'SEL generator*' --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestLogEntrySELGenerator$' .)
```

## System storage inventory

`ComputerSystem.Storage` declares one collection link. The collection advertises
a `Members` array and an optional next page. Both SDKs read the two declared
pages and three subsystem URIs in the synthetic case. Both return the disk shelf
and RAID array in service order and attribute the middle HTTP 404 to its member URI.
An omitted or null collection link requires zero reads. A declared empty
collection requires one. A nonstandard array in `ComputerSystem.Storage` produces
a MoonRedfish decoding error. GoFish treats it as an empty link. Neither requests
an array element in that case.
[DMTF ComputerSystem v1.27.0](https://redfish.dmtf.org/schemas/v1/ComputerSystem.v1_27_0.json) ·
[DMTF StorageCollection](https://redfish.dmtf.org/schemas/v1/StorageCollection.json) ·
[GoFish v0.27.0 ComputerSystem.Storage](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/computersystem.go#L1549-L1554)

The initial packaged fixture read a shelf's two declared drives in order, then followed
the other subsystem's volume to its members, spare and controller. A separate
fixture puts a 404 in the shelf's own `Drives` array. MoonRedfish's strict
`client.drives` raises the error. GoFish's `Storage.Drives()` returns both
readable disks and the failure URI.
[GoFish v0.27.0 Storage.Drives](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storage.go#L741-L744)

```sh
moon test system_storage_wbtest.mbt --frozen --target native --deny-warn
(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestSystemStorage(Inventory|Empty)$' .)
python3 tools/test_packaged_inventory.py
```

## Direct storage drives

DMTF defines `Storage.Drives` as the drives attached to the controllers represented
by that subsystem. GoFish reads these top-level links with `GetObjects`. For
three declared disks with a middle HTTP 404, both GoFish and MoonRedfish's
`storage.drives(client)` return the first and third in declaration order, with
one error keyed by the middle URI. The in-memory trace contains one read of each
of the three links. Missing, null and empty arrays issue zero reads in MoonRedfish.
[DMTF Storage v1.21.0](https://redfish.dmtf.org/schemas/v1/Storage.v1_21_0.json) ·
[GoFish v0.27.0 Storage.Drives](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storage.go#L741-L744)

The packaged fixture combines the missing subsystem with the missing shelf disk.
The shelf reports `bay3` and retains `bay2` (512-byte blocks) then `bay1`
(4096-byte blocks). The second readable subsystem reports its RAID1 volume,
members, spare and controller. The commands in [System storage inventory](#system-storage-inventory)
exercise both levels.

## Thermal subsystem metrics

[Redfish ThermalMetrics v1.3.2](https://redfish.dmtf.org/schemas/v1/ThermalMetrics.v1_3_2.json)
is advertised on `ThermalSubsystem` and reports thermal management, not whole-chassis
power. The selected GoFish v0.27.0 and MoonRedfish fixtures agree on intake 23.5 °C,
the ordered temperature excerpts, airflow 7.5 m³/min, pressure difference −0.125 kPa,
power 84.25 W, energy 1.25 kWh and exact heater seconds. The traces do not fetch the
source sensor URIs. Both implementations use a populated inline result once, then
fetch the linked metrics on the next call. MoonRedfish independently checks
missing versus null, numeric zero and strict rejection of malformed readings. GoFish
does not distinguish every absent/null field; this is not full schema equivalence.
[GoFish v0.27.0 ThermalSubsystem.ThermalMetrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalsubsystem.go#L185-L188)

```sh
moon test thermal_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^(TestThermalMetricsInventory|TestInlineThermalMetricsThenLinked)$' .
python3 tools/test_packaged_inventory.py
```

## Chassis environment metrics

[Redfish EnvironmentMetrics v1.5.0](https://redfish.dmtf.org/schemas/v1/EnvironmentMetrics.v1_5_0.json)
provides whole-device readings, separate from thermal subsystem measurements.
The synthetic readers agree on ambient 19.75 °C and device 26 °C, relative
humidity 40%, power 825.5 W, and separate 18,000 J and 0.005 kWh readings.
The GoFish comparison also checks the fan percentages in declared order,
voltage, current, load and absolute humidity. Neither fixture requests the
sensor source or power-limit control URI. The [saved power example](../../tools/fixtures/power-cooling-locations.json)
reports a 900.25 W set point and 825.5 W measured power. GoFish and MoonRedfish
read the set point from `PowerLimitWatts.SetPoint`. MoonRedfish preserves zero,
explicit null and missing values, including an excerpt with other fields only.
The packaged inventory continues after one chassis's environment link returns
404 and prints the other chassis's readings.
The saved sled separately declares class `A3`, direction `FrontToBack` and `ThermalManagedByParent: false`. GoFish uses a plain bool, so its test also checks the original JSON for explicit false and verifies that only the sled was read. The MoonRedfish profile preserves unknown names, null and missing values. [DMTF Chassis v1.28.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_28_0.json)
The same sled reports total power consumption bounds of 0 W and 312.75 W. `PoweredByParent` is explicitly `false` in the saved JSON. The GoFish fixture records one read of the sled. The MoonRedfish profile preserves each field independently when the parent and power metrics are absent.
[GoFish v0.27.0 Chassis.EnvironmentMetrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L965-L968)

```sh
moon test environment_metrics_wbtest.mbt chassis_environment_example_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ChassisEnvironmentMetrics|SavedEnvironmentPowerLimit|SavedChassisThermalProfile|SavedChassisPowerProfile)$' .
python3 tools/test_packaged_inventory.py
```

## Power supply measurements

[Redfish PowerSupplyMetrics v1.2.0](https://redfish.dmtf.org/schemas/v1/PowerSupplyMetrics.v1_2_0.json)
defines per-supply measurements. The shared synthetic checks keep the 1600 W
nameplate capacity separate from 632.5 W input and 580.25 W output, with output
rail readings 486 W and 0 W in order. Both readers retain the 42.25 °C temperature,
reported metrics health and other selected electrical readings. The declared
source sensor is not fetched. MoonRedfish also tests legacy supplies, absent/null
links, exact preservation of zero and one-time expanded reads. The packaged
example reports a separate metrics 404 for another otherwise readable supply.
Input phase current, voltage, power and energy have [named accessors](#power-supply-input-phase-readings).
[GoFish v0.27.0 PowerSupplyUnit.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersupply.go#L300-L303)

The v0.27.0 measurement check reads the supply with `GetPowerSupplyUnit` and calls `Metrics()`.
In that version, `PowerSubsystem.PowerSupplies()` returns `[]*PowerSupply`. The v0.28.0
collection getter returns `[]*PowerSupplyUnit`. [Upstream PR #592](https://github.com/stmcginnis/gofish/pull/592)

```sh
moon test power_supply_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerSupplyMetricsInventory$' .
python3 tools/test_packaged_inventory.py
```

## Declared battery inventory

[Redfish Battery v1.5.0](https://redfish.dmtf.org/schemas/v1/Battery.v1_5_0.json)
describes batteries and supercapacitors in a power subsystem. Both readers
retain B (charging, 81 Wh actual, 96 Wh rated) then A (idle, 0 Wh actual,
rated capacity unreported) across two pages. They associate a separate 404
with the unavailable member and do not request the state-of-health sensor URI.
The SDK preserves missing versus null; the strict collection entry point fails
on a member error. This is inventory, not a charge-percentage calculation.
[GoFish v0.27.0 PowerSubsystem.Batteries](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersubsystem.go#L132-L138)

```sh
moon test battery_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerSubsystemBatteryInventory$' .
python3 tools/test_packaged_inventory.py
```

The pinned `schemas/battery.go` declares `Manufacturer`, `Model`, `PartNumber`,
`SparePartNumber` and `SerialNumber` as strings on Battery. The local SDK test
covers the five saved properties and distinguishes omitted values, explicit nulls
and empty strings. Run `--battery-identity-demo` in the packaged hardware
example to see the synthetic identifiers.

The same pinned source declares four further strings on Battery. `ProductionDate`
records manufacture and `ServicedDate` records entry into active service
(added in Battery v1.5.0). `Version` identifies the hardware revision and
`FirmwareVersion` identifies the firmware revision. The battery test covers
distinct offsets, fractional seconds, version text and partial records.

The same Battery source declares a `Location` object and three independent
booleans for `LocationIndicatorActive`, `HotPluggable` and `Replaceable`.
The saved battery test exercises zero-valued placement, partial location data
and mixed flag values using the existing equipment-location decoder.

## Battery measurements

[Redfish BatteryMetrics v1.1.0](https://redfish.dmtf.org/schemas/v1/BatteryMetrics.v1_1_0.json)
adds real measurements to an explicitly declared battery. The synthetic fixture
reports 67.5% charge, 5.25 Ah stored charge, 63 Wh stored energy and 27.75 °C;
these are independent of the nameplate and reported capacity in the inventory.
The comparison also checks electrical readings and array order, declared counts,
zero and null readings, cycles, and the reported C-rate and E-rate. Neither
reader fetches the charge sensor URI. MoonRedfish retains missing/null and
does not derive measurements or implement actions.
[GoFish v0.27.0 Battery.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/battery.go#L304-L307)

```sh
moon test battery_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestBatteryMetricsInventory$' .
python3 tools/test_packaged_inventory.py
```

## Physical drive counters

[Redfish DriveMetrics v1.3.0](https://redfish.dmtf.org/schemas/v1/DriveMetrics.v1_3_0.json)
defines cumulative usage and health counters. The synthetic readers agree on
drive error counts and block counters above 2⁵³, including 9,223,372,036,854,775,807
KiB read, without rounding. MoonRedfish retains missing/null, rejects overflow and
non-integral counters, and does not derive throughput. The packaged fixture
reports one metrics result for a disk also listed under PCIe and RAID, followed
by a separate metrics 404 for an otherwise readable shelf drive. The separate
[SMART check](#embedded-nvme-smart) covers optional NVMe-specific fields.
[GoFish v0.27.0 Drive.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L794-L797)

```sh
moon test drive_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDriveMetricsInventory$' .
python3 tools/test_packaged_inventory.py
```

## Storage controller counters

[Redfish StorageControllerMetrics v1.1.0](https://redfish.dmtf.org/schemas/v1/StorageControllerMetrics.v1_1_0.json)
describes controller memory and state counters. The synthetic volume advertises
one controller, which advertises its metrics at a separate URI. Both readers
preserve exact ECC and parity counts above 2⁵³ and a reported zero. The MoonRedfish
cases distinguish null from missing and verify one inline read before the linked
read. No counter is attributed to a physical drive, and none is reset.
[GoFish v0.27.0 StorageController.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagecontroller.go#L452-L455)

```sh
moon test storage_controller_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageControllerMetricsInventory$' .
python3 tools/test_packaged_inventory.py
```

## Processor observations

[Redfish ProcessorMetrics v1.7.0](https://redfish.dmtf.org/schemas/v1/ProcessorMetrics.v1_7_0.json)
defines per-processor observations. Both readers keep the 2850 MHz operating
speed separate from the 2675.5 MHz legacy average. The synthetic fixture checks
6.5 °C thermal margin, distinct `PT2.5S` power-limit and `PT0S` thermal-limit
durations, exact core error counts above 2⁵³, and an unfetched voltage source.
The packaged snapshot includes the CPU's separate 3300 MHz maximum speed.
MoonRedfish retains raw per-core, cache and PCIe details and performs no action.
[GoFish v0.27.0 Processor.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/processor.go#L783-L787)

```sh
moon test processor_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestProcessorMetricsInventory$' .
python3 tools/test_packaged_inventory.py
```

## Module memory counters

[Redfish MemoryMetrics v1.8.0](https://redfish.dmtf.org/schemas/v1/MemoryMetrics.v1_8_0.json)
reports counters by interval. The synthetic DIMM reports 3 corrected and 0
uncorrectable ECC errors in its current period, versus 21 and 1 over its
lifetime. Both readers retain the exact 64-bit block and error counts, separate
indeterminate errors, and selected health and bandwidth observations. The
example displays reported speed 4800 without inventing the unit; the schema
permits MHz or MT/s depending on the memory technology. MoonRedfish does not
sum across DIMMs, fabricate a missing period or clear any counters.
[GoFish v0.27.0 Memory.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memory.go#L951-L955)

```sh
moon test memory_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestMemoryModuleMetricsInventory$' .
python3 tools/test_packaged_inventory.py
```

## Embedded NVMe SMART

[Redfish StorageControllerMetrics v1.1.0](https://redfish.dmtf.org/schemas/v1/StorageControllerMetrics.v1_1_0.json)
defines the embedded SMART object shared by storage controllers and physical
drives. Both readers preserve an explicit 112.5% wear estimate, exact integral
data-unit counts greater than 2⁵³, the ordered temperatures 55.25 °C, null and
0 °C, and the device and endurance-group warning values. The trace contains only
the declared drive and controller metrics reads, not any extra SMART request.
The MoonRedfish accessor independently checks missing, null, false and malformed
values without invalidating generic metrics. The packaged snapshot reports drive
and controller observations separately and does not infer health from wear.
[GoFish v0.27.0 NVMeSMARTMetrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagecontrollermetrics.go#L84-L195)

```sh
moon test nvme_smart_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestEmbeddedNvmeSMARTMetrics$' .
python3 tools/test_packaged_inventory.py
```

## Per-component environment metrics

The [pinned drive](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L789-L792),
[memory](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memory.go#L941-L944),
[processor](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/processor.go#L778-L781)
and [controller](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagecontroller.go#L447-L450)
all expose explicit environment links. The synthetic checks read each owner's
distinct temperature and power, without fetching the companion `Metrics` route
or the excerpt source. MoonRedfish verifies that two independently expanded
links are each used once before their own linked reads. The packaged example
prints each result next to its component and does not infer an aggregate.

```sh
moon test component_environment_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestComponentEnvironmentMetrics$' .
python3 tools/test_packaged_inventory.py
```

## Power subsystem budget

[Redfish PowerSubsystem v1.1.3](https://github.com/DMTF/Redfish-Publications/blob/main/json-schema/PowerSubsystem.v1_1_3.json)
separates the allocatable capacity from current and requested budgets. In the
synthetic fixture both readers report 1500.5 W available to allocate, a
1100.25 W current budget and a 1300 W request. The subsystem reports health
`OK` and rollup `Warning`. Only the chassis and its declared subsystem are
read in the focused tests. The packed example shows this alongside per-supply
nameplate and measured input/output values, not as another draw measurement.
MoonRedfish does not emulate the pinned GoFish vendor-specific coercion of malformed
allocation JSON. Standard allocation objects are checked; no mutation is performed.
[GoFish v0.27.0 PowerSubsystem](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersubsystem.go#L16-L47)

```sh
moon test power_subsystem_summary_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerSubsystemBudgetSummary$' .
python3 tools/test_packaged_inventory.py
```

## Battery protected components

[Redfish Battery v1.5.0](https://redfish.dmtf.org/schemas/v1/Battery.v1_5_0.json)
defines the memory and storage-controller links for battery-backed components.
The two synthetic explicit readers retain the same readable memory order and
controller and key each unavailable component by its own URI. MoonRedfish
also exposes the declaration without a GET. The packaged example links a
previously read DIMM and controller and distinguishes a declared DIMM outside
the snapshot from a failed read. No member is queried for that local join.
[GoFish v0.27.0 Battery navigation](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/battery.go#L289-L297)

```sh
moon test battery_protection_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestBatteryProtectedComponents$' .
python3 tools/test_packaged_inventory.py
```

## Chassis assembly parts

[Redfish Assembly v1.6.1](https://redfish.dmtf.org/schemas/v1/Assembly.v1_6_1.json)
defines an ordered set of embedded records. The synthetic readers retain two
parts, the system board and backplane, without inferring the reported count
from array length. Both retain the selected part numbers, SKU, replaceability
and health. The board's binary image URI is metadata in the result, not another
request. MoonRedfish verifies null versus missing fields and one expanded
read before a linked read. The packaged example prints only selected part
metadata; it does not expose serial numbers or the image URI.
[GoFish v0.27.0 Chassis.Assembly](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L944-L947)

```sh
moon test assembly_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestChassisAssemblyInventory$' .
python3 tools/test_packaged_inventory.py
```

## Compute and storage assembly catalogs

The pinned [processor](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/processor.go#L757-L761),
[memory](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/memory.go#L928-L932),
[drive](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L776-L780)
and [controller](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagecontroller.go#L434-L438)
read their own advertised Assembly resources. Both synthetic readers retain
each owner's distinct part record and declared binary-data URI, with no image
request. The MoonRedfish fixture separately checks unreported catalogs and
one-time expanded data. The packaged snapshot shows each catalog's own part
number, without substituting chassis assembly data.

```sh
moon test component_assembly_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestComputeStorageComponentAssembly$' .
python3 tools/test_packaged_inventory.py
```

## Power and cooling assembly catalogs

The pinned [standalone fan](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/fan.go#L169-L173),
[power supply unit](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powersupply.go#L287-L291)
and [battery](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/battery.go#L299-L303)
can read their advertised Assembly resources. Both synthetic readers retain
the distinct supplied part numbers and never request the binary image URI.
The MoonRedfish legacy embedded power and thermal models make no guessed
assembly request. The separate legacy GoFish `ThermalFan.Assembly` capability
is not covered. The packaged example distinguishes catalogs from metrics.

```sh
moon test power_cooling_assembly_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerCoolingComponentAssembly$' .
python3 tools/test_packaged_inventory.py
```

## Network and PCIe assembly catalogs

The pinned [network adapter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/networkadapter.go#L226-L230)
and [PCIe device](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciedevice.go#L331-L335)
read their own advertised part catalogs. The synthetic traces stop at each
advertised catalog and do not follow binary-image URIs. The packaged inventory
discovers the adapter through the chassis and preserves the PCIe function and
drive associations alongside the device's separate assembly catalog.

```sh
moon test network_pcie_assembly_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkPCIeComponentAssembly$' .
python3 tools/test_packaged_inventory.py
```

## Assembly member identity and reported flags

[Redfish Assembly v1.6.1](https://redfish.dmtf.org/schemas/v1/Assembly.v1_6_1.json)
scopes `MemberId` to its embedded array. The fixtures retain four distinct local
members numbered `0` under four catalog URIs. The SDK uses the URI and member ID
together. For each of Replaceable and ReadyToRemove, GoFish v0.27.0's native
`bool` yields false for omitted, null or explicit false on new records.
MoonRedfish keeps those states distinct and keeps each flag independent of the
other. It does not infer removal safety or perform additional reads.
[GoFish v0.27.0 AssemblyData flags](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/assembly.go#L132-L146)

```sh
moon test assembly_inventory_wbtest.mbt component_assembly_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^(TestAssemblyOptionalBoolReference|TestComputeStorageComponentAssembly)$' .
python3 tools/test_packaged_inventory.py
```

## Thermal filter inventory

[Redfish Filter v1.1.0](https://redfish.dmtf.org/schemas/v1/Filter.v1_1_0.json)
describes reported coolant filter metadata and service observations. Both
synthetic readers keep B then A across two pages, with one unavailable filter
recorded by URI. B reports 1200.5 service hours versus 5000 rated and 1.45 kPa
liquid pressure difference. A reports zero hours and a null rated value.
The source URI is retained but not fetched. MoonRedfish additionally checks
null and absent links and has no servicing or reset operations.
[GoFish v0.27.0 ThermalSubsystem.Filters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalsubsystem.go#L156-L162)

```sh
moon test filter_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestThermalSubsystemFilterInventory$' .
python3 tools/test_packaged_inventory.py
```

## Thermal pump inventory

[Redfish Pump v1.2.0](https://redfish.dmtf.org/schemas/v1/Pump.v1_2_0.json)
separates measured pump speed from speed-control settings. Both synthetic
readers retain B then A across two pages and report the omitted member's 404
under its URI. B reports 72.5%, 1200 RPM and 156.25 kPa inlet pressure.
A reports an explicit zero percent and a null inlet pressure, without
reporting RPM. The read trace stops at those members. Sensor and control
URIs are not followed and the SDK performs no controls.
The separate [saved pump](../../tools/fixtures/power-cooling-locations.json)
has asset tag `00073` and user label `Pump A`. Both readers return its own
`P-00` service label, `Pump drawer` context, part ordinal 0 and rack offset 0.
Both readers preserve the production timestamp including its fractional seconds and UTC offset,
the hardware revision `0003-Rev.C`, the firmware version `FW-7.2` and the reported inactive
indicator. The GoFish test checks the saved JSON for an explicit `false` because its bool
field also defaults to false when omitted. Each comparison reads only the selected pump.
[GoFish v0.27.0 ThermalSubsystem.Pumps](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalsubsystem.go#L177-L183)

```sh
moon test pump_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ThermalSubsystemPumpInventory|SavedPumpAssetLocation|SavedPumpProductionAndIndicator)$' .
python3 tools/test_packaged_inventory.py
```

## Thermal heater inventory

The [DMTF Redfish Resource and Schema Guide, Heater v1.0.2](https://redfish.dmtf.org/schemas/v1/DSP2046_2025.2.pdf)
describes heaters serving chassis components. Both synthetic readers keep B
(CPU heater, OK) then A (board heater, Warning) across two pages, with one 404
recorded by URI. MoonRedfish distinguishes missing, null and false hot-plug
flags, while the pinned GoFish field is a native bool. Neither scoped inventory
case reads the advertised processor, assembly or metrics links or performs
a control operation.
[GoFish v0.27.0 ThermalSubsystem.Heaters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalsubsystem.go#L164-L170)

```sh
moon test heater_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestThermalSubsystemHeaterInventory$' .
python3 tools/test_packaged_inventory.py
```

## Individual heater measurements

The [DMTF Redfish Data Model Specification, HeaterMetrics v1.0.2](https://redfish.dmtf.org/schemas/v1/DSP0268_2025.3.pdf)
defines per-heater observations. The synthetic readers preserve zero
pre-power-on seconds and the exact 9,007,199,254,740,993 runtime seconds from
the fixture, measured power 24.75 W and ordered temperature readings without
fetching the excerpt sources. The packaged snapshot displays separate
service-reported subsystem totals and individual metrics. Neither reader
runs a reset action in these cases.
[GoFish v0.27.0 Heater.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/heater.go#L170-L174)

```sh
moon test heater_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestHeaterMeasurements$' .
python3 tools/test_packaged_inventory.py
```

## Thermal leak detection summary

[Redfish LeakDetection v1.2.0](https://redfish.dmtf.org/schemas/v1/LeakDetection.v1_2_0.json)
describes reported leak detector groups. Both synthetic readers retain humidity
42.25%, ordered detector states `Critical` and `Unavailable`, and reported
group health `Warning`. The core case also observes an explicit null state
and a count separate from the local array length. The traces do not request
the detector, humidity sensor or deprecated detector collection. The SDK
keeps null and missing separate and does not derive an alert.
[GoFish v0.27.0 ThermalSubsystem.LeakDetection](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalsubsystem.go#L172-L175)

```sh
moon test leak_detection_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestThermalSubsystemLeakDetection$' .
python3 tools/test_packaged_inventory.py
```

## Chassis leak detector inventory

[Redfish LeakDetector v1.6.0](https://redfish.dmtf.org/schemas/v1/LeakDetector.v1_6_0.json)
defines individual detector observations. Both synthetic readers retain the
return detector and inlet detector across pages, with a third member's 404 at
its URI. The return detector reports `Warning`, 0.125 A and 5 V. The inlet
reports `Unavailable`, disabled, with null voltage. MoonRedfish does not
synthesize state or follow sensor sources. The packaged fixture shows the
return detector's separate reported `Warning` alongside an embedded group
observation of `Critical`, without merging them.
In the [saved asset fixture](../../tools/fixtures/power-cooling-locations.json),
both readers return the selected detector's user label `Drip tray A`, service
label `LD-00`, position context, part ordinal 0 and rack offset 0. The GoFish
test records one read. MoonRedfish also distinguishes omitted fields, explicit
nulls, an empty label and an empty location object.
Both readers also read the saved warning and critical reaction names and the
delay in seconds. GoFish uses a plain integer for the delay, so the test
checks its original JSON for an explicit zero. The MoonRedfish test preserves
an unknown reaction name, null and omitted fields independently of detector state.
[GoFish v0.27.0 Chassis.LeakDetectors](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L978-L985)

```sh
moon test leak_detector_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ChassisLeakDetectorInventory|SavedLeakDetectorLocation|SavedLeakDetectorReactionSettings)$' .
python3 tools/test_packaged_inventory.py
```

## Thermal coolant connectors

[Redfish CoolantConnector v1.3.0](https://redfish.dmtf.org/schemas/v1/CoolantConnector.v1_3_0.json)
defines separate measurements and control fields. Both synthetic readers
retain connector B then A across pages and report the unavailable member by
URI. B reports 8.25 L/min, 4.5 °C temperature difference, 12.75 kPa pressure
difference, 2.3 kW heat removed and 64.5% measured valve position. A reports
zero flow and position and null temperature difference. The traces never read
the sensor, manager or control links. No setpoint is substituted for a
missing measurement and no valve action is implemented.
The [saved connector B](../../tools/fixtures/power-cooling-locations.json) has supply and return pressures of 121.5 and 100.25 kPa and temperatures of 0 and 23.75 °C. Its independently reported differences are 18 kPa and 7.5 °C. The supply pressure includes a sensor URI. B reports 8.25 L/min measured flow and 16.5 L/min rated flow. The pressure at which that rating applies is 135.75 kPa, and the rated maximum pressure is 225.5 kPa. The fixed GoFish comparison reads only B.

The same synthetic connector reports manufacturer `Example Thermal`, model `CX-02`, part `00042`, spare part `00910`, serial `00000087` and SKU `00067-K`. Its `LocationIndicatorActive` is `true`. GoFish reads the same values from connector B. The offline identity example preserves an empty SKU, a reported `false` indicator, explicit `null` and missing properties.

[GoFish v0.27.0 ThermalSubsystem.CoolantConnectors](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalsubsystem.go#L140-L146)

```sh
moon test coolant_connector_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ThermalSubsystemCoolantConnectorInventory|ReportedConnectorReadingsAndRatings|ReportedConnectorIdentity)$' .
python3 tools/test_packaged_inventory.py
```

## Thermal equipment summary

[Redfish ThermalEquipment v1.2.0](https://redfish.dmtf.org/schemas/v1/ThermalEquipment.v1_2_0.json)
defines the service-level thermal equipment summary. The synthetic readers
agree on health `OK`, health rollup `Warning`, and a declared loop group's
`Warning` health. The MoonRedfish reader retains ordered loop URIs locally.
Only the service root and advertised ThermalEquipment resource are read by the
navigation case; no loop or collection is needed to decode the declaration.
[GoFish v0.27.0 Service.ThermalEquipment](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L557-L561)

```sh
moon test thermal_equipment_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestServiceThermalEquipmentSummary$' .
python3 tools/test_packaged_inventory.py
```

## Thermal equipment cooling loop inventory

[Redfish CoolingLoop v1.1.0](https://redfish.dmtf.org/schemas/v1/CoolingLoop.v1_1_0.json)
distinguishes coolant observations from rated flow and pressure. The synthetic
readers traverse an advertised collection, keep loop B before A, and report
the unavailable member by URI. B has 89.5% coolant level, separate level
and quality statuses, and ordered equipment names. A has null level and zero
rated flow. MoonRedfish retains missing/null distinctions and does not request
equipment names, manager addresses, connector links or the sensor source.
The saved loop named `Demo primary loop` reports user label `Loop 004` and an inactive
indicator. A separate collection member reports an active indicator; another omits both
properties. GoFish uses a string and a bool, so omitted values decode to an empty string
and false. MoonRedfish retains omissions, explicit nulls and reported values independently.
The schema permits null name entries. Pinned GoFish decodes a null slot to an
empty string, as does the existing MoonRedfish string-array view. MoonRedfish's
additional entry accessors and inventory example preserve the distinct null
and empty slots in order without adding requests.
[GoFish v0.27.0 ThermalEquipment.CoolingLoops](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalequipment.go#L102-L109)

```sh
moon test cooling_loop_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ThermalEquipmentCoolingLoopInventory|ReportedLoopAndUnitCoolant)$' .
python3 tools/test_packaged_inventory.py
```

## Reported loop and unit coolant

[CoolingLoop v1.1.0](https://redfish.dmtf.org/schemas/v1/CoolingLoop.v1_1_0.json) defines the shared coolant object used by [CoolingUnit v1.5.0](https://redfish.dmtf.org/schemas/v1/CoolingUnit.v1_5_0.json). GoFish v0.27.0 decodes both into `schemas.Coolant`. Additive percent is by volume and both service-hour fields support fractions.

In the [synthetic archive](../../tools/fixtures/power-cooling-locations.json), the loop reports Water, Sample A, 1.25 percent, zero used hours and 1200.5 rated hours. The unit reports FutureFluid, a null additive name, zero percent and 10.75 used hours. It omits rated hours. GoFish preserves the unknown type, zeroes and fractions, and decodes the null name as an empty string. The MoonRedfish view distinguishes absent properties, explicit nulls and reported values at both levels.

The same loop reports density of 997.25 kg/m³ and specific heat capacity of 4.1875 kJ/(kg·K). The schema defines both at room temperature and atmospheric pressure. Its `ServicedDate` is `2025-06-18T09:15:30.250+05:30`, the reported time of last service or quality testing. The SDK preserves that string. The unit omits density and explicitly reports null for both specific heat and date. GoFish gives nil for both numeric fields and an empty date string on the unit.

[CoolantConnector v1.3.0](https://redfish.dmtf.org/schemas/v1/CoolantConnector.v1_3_0.json) references the same `Coolant` definition. Connector B in the same archive declares links to the loop and unit, and reports its own `Dielectric` type, 2.5 service hours and explicit null density. Its additive and serviced date are omitted. The fixed GoFish connector test records a single read of B.

```sh
moon test cooling_loop_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReported(LoopAndUnit|Connector)Coolant$' .
```

## Cooling loop connector sides

[Redfish CoolingLoop v1.1.0](https://redfish.dmtf.org/schemas/v1/CoolingLoop.v1_1_0.json)
declares separate primary and secondary connector collections. Both synthetic
readers retain two primary items across pages and one unavailable URI. The
secondary item shares local ID `0` with a primary item but has a distinct URI
and zero flow versus 7.25 L/min on the primary item. Null and missing readings
remain distinct in MoonRedfish, and neither reader fetches manager or sensor
data. The opposite side is not needed by either read.
[GoFish v0.27.0 CoolingLoop connector getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingloop.go#L196-L210)

```sh
moon test cooling_loop_connectors_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestCoolingLoopConnectorSides$' .
python3 tools/test_packaged_inventory.py
```

## Thermal equipment cooling unit categories

[Redfish CoolingUnit v1.5.0](https://redfish.dmtf.org/schemas/v1/CoolingUnit.v1_5_0.json)
defines the selected identity and watt ratings. Both readers use four separate
advertised collections. The paginated CDU listing keeps B then A and the
unavailable member by URI. On 64-bit hosts both read a synthetic 9,007,199,254,740,993 W
capacity exactly; A has zero capacity and no reported numeric heat-loss value.
The RPU member reports health but no type; the collection name is not a fallback.
No configuration, component or metrics resources are requested.

In the [saved archive](../../tools/fixtures/power-cooling-locations.json), CDU U1 declares asset tag `00047`, service label `CDU-04` and part location context `Module bay B`. The linked chassis reports a different label. The fixed GoFish comparison reads only U1. The MoonRedfish location view preserves the state of each selected field and of the location object itself.
The same U1 reports production date `2024-03-14T06:07:08.1250-03:30`, hardware version
`0004-Rev.B`, firmware `FW-2.8` and user label `CDU 07`. Both readers preserve the
date text and both versions. The MoonRedfish archive view keeps an explicitly empty label
distinct from an omitted property or a null, even when the resource has a name.

[GoFish v0.27.0 ThermalEquipment collection getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/thermalequipment.go#L94-L134)

```sh
moon test cooling_unit_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ThermalEquipmentCoolingUnitCategories|ReportedCoolingUnitAssetLocation)$' .
python3 tools/test_packaged_inventory.py
```

## Cooling unit declared singletons

[Redfish CoolingUnit v1.5.0](https://redfish.dmtf.org/schemas/v1/CoolingUnit.v1_5_0.json)
defines independently advertised assembly, environment metrics and leak
detection resources. In both readers, the expanded unit temperature is
21.5 °C without a request; the next explicit read fetches 22 °C. The part
catalog and leak summary use their exact links. The leak summary's `OK` and
the group's `Warning` stay separate. No chassis, part image, sensor or
detector source is requested. MoonRedfish distinguishes missing and null
declarations from a declared link that returns 404.
[GoFish v0.27.0 CoolingUnit getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingunit.go#L322-L344)

```sh
moon test cooling_unit_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestCoolingUnitDeclaredSingletons$' .
python3 tools/test_packaged_inventory.py
```

## Cooling unit component collections

[Redfish CoolingUnit v1.5.0](https://redfish.dmtf.org/schemas/v1/CoolingUnit.v1_5_0.json)
declares independent filter, pump and connector collections. Both readers
retain two paginated filters and one unavailable URI; other collections still
report the pump's 35% measured speed and the two connectors' separate 7.25
and zero L/min readings. Both connectors use local ID `0` but have distinct
URIs. The individual getters read only their selected collection and members;
they never request sensor sources, other collections or action targets.
[GoFish v0.27.0 CoolingUnit collection getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingunit.go#L332-L376)

```sh
moon test cooling_unit_parts_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestCoolingUnitDeclaredComponentCollections$' .
python3 tools/test_packaged_inventory.py
```

## Cooling unit reservoir inventory

[Redfish Reservoir v1.0.2](https://redfish.dmtf.org/schemas/v1/Reservoir.v1_0_2.json)
defines separate capacity, measured fluid level, level status, pressure and
resource health. Both readers retain B and A in order across pages and report
the unavailable member by URI. B has 47.25 L of capacity, 36.5% observed fill,
`Warning` level status, zero internal pressure and `OK` resource health.
MoonRedfish preserves A's null level versus its zero capacity and missing
pressure. Neither reader requests sensors, filters or assembly resources.
[GoFish v0.27.0 CoolingUnit.Reservoirs](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingunit.go#L361-L367)

```sh
moon test reservoir_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestCoolingUnitReservoirInventory$' .
python3 tools/test_packaged_inventory.py
```

## Cooling unit containment

[Redfish Chassis v1.28.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_28_0.json)
and [CoolingUnit v1.5.0](https://redfish.dmtf.org/schemas/v1/CoolingUnit.v1_5_0.json)
declare containment separately in each direction. Both reference readers
follow only the selected links when asked and retain each unavailable URI.
MoonRedfish's local link readers add no requests; the example displays two
chassis declaring the same unit, an unavailable unit, and a different URI
ending in the same local ID outside the cooling equipment snapshot. It does
not infer a reverse edge or follow unrelated `CooledBy` links.
[GoFish v0.27.0 Chassis.CoolingUnits](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L857-L861),
[CoolingUnit.Chassis](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingunit.go#L304-L308)

```sh
moon test cooling_topology_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDeclaredCoolingUnitContainment$' .
python3 tools/test_packaged_inventory.py
```

## Reservoir declared components

[Redfish Reservoir v1.0.2](https://redfish.dmtf.org/schemas/v1/Reservoir.v1_0_2.json)
provides the reservoir's own part and filter links. Both readers use an
expanded part catalog without a request, then retrieve its advertised URI
on the next explicit read. The single readable filter has zero service hours
and 0.25 kPa differential pressure. Its unavailable neighbor is retained by
URI. Neither the part image nor the pressure sensor is requested.
[GoFish v0.27.0 Reservoir getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/reservoir.go#L141-L152)

```sh
moon test reservoir_components_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReservoirDeclaredComponents$' .
python3 tools/test_packaged_inventory.py
```

## Cooling unit redundancy declarations

[Redfish CoolingUnit v1.5.0](https://redfish.dmtf.org/schemas/v1/CoolingUnit.v1_5_0.json)
defines separate redundancy groups for units, connectors, filters and pumps.
Both readers report the selected case's four groups and retain `Warning`
for the unit group independently of the unit's `OK` status. MoonRedfish
keeps the two distinct connector member URIs, despite matching local IDs,
and all other group declarations without member requests. The pinned Go
comparison verifies connector order with an explicit synthetic group lookup
only after verifying there were no member reads during decoding.
[GoFish v0.27.0 CoolingUnit](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingunit.go#L45-L138)

```sh
moon test cooling_unit_redundancy_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestCoolingUnitDeclaredRedundancy$' .
python3 tools/test_packaged_inventory.py
```

## Coolant connector peer declarations

[Redfish CoolantConnector v1.3.0](https://redfish.dmtf.org/schemas/v1/CoolantConnector.v1_3_0.json)
defines separate links to peer chassis, the peer loop and the peer unit.
Both readers fetch only explicitly selected peer resources, retain an
unavailable chassis by URI, and do not follow further relationships.
MoonRedfish also exposes the locally declared URIs with missing/null
distinctions, which the snapshot prints without extra requests. Neither
reader follows the operator's loop label or cooling manager address.
[GoFish v0.27.0 CoolantConnector peer getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolantconnector.go#L339-L358)

```sh
moon test coolant_connector_topology_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestCoolantConnectorDeclaredPeers$' .
python3 tools/test_packaged_inventory.py
```

## Service root telemetry summary

[Redfish TelemetryService v1.4.1](https://redfish.dmtf.org/schemas/v1/TelemetryService.v1_4_1.json)
defines service status, an enable flag, a minimum duration and a maximum
report count. Both readers preserve the reported `false`, `PT5.25S`, zero
and `Warning` values without touching report, trigger or action endpoints.
MoonRedfish distinguishes explicit null and missing from those values and
exposes the two declared report collection URIs as metadata only.
[GoFish v0.27.0 Service.TelemetryService](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L552-L556)

```sh
moon test telemetry_service_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestServiceRootTelemetrySummary$' .
python3 tools/test_packaged_inventory.py
```

## Inline telemetry metric reports

[Redfish MetricReport v1.5.2](https://redfish.dmtf.org/schemas/v1/MetricReport.v1_5_2.json)
allows reported value text or JSON null and treats sample timestamps
independently of report creation. MoonRedfish reads collection pages only,
preserving service order and link-only URIs without requesting expansion.
Both local decoders preserve repeated ID/pointer samples with distinct
timestamps, adjacent large integer strings, `"null"`, arrays and booleans.
MoonRedfish additionally distinguishes JSON null from an absent sample value.
[Redfish MetricReportDefinition v1.4.7](https://redfish.dmtf.org/schemas/v1/MetricReportDefinition.v1_4_7.json)
specifies that a member GET can generate an `OnRequest` report. No report
member, definition or property pointer is fetched here. The reference
compares data decoding, not GoFish's member navigation.
[GoFish v0.27.0 MetricReport](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/metricreport.go#L14-L63)

```sh
moon test metric_report_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestInlineTelemetryMetricReportValues$' .
python3 tools/test_packaged_inventory.py
```

## Telemetry metric report definition metadata

[Redfish MetricReportDefinition v1.4.7](https://redfish.dmtf.org/schemas/v1/MetricReportDefinition.v1_4_7.json)
distinguishes definition mode and settings from report data. Both readers
preserve `Periodic` and `OnRequest` definitions in service order across pages
and retain the unavailable definition URI. The periodic definition reports
`false`, `PT5.25S` and zero occurrences; MoonRedfish separately preserves the
second definition's null enable flag and schedule. The explicit saved-report
definition read fetches only that definition. No report, trigger or metric
property is read; the MoonRedfish fixture also verifies that default expansion
is not applied to definition collection navigation.
[GoFish v0.27.0 TelemetryService.MetricReportDefinitions](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/telemetryservice.go#L300-L307)

```sh
moon test metric_report_definition_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestTelemetryMetricReportDefinitionMetadata$' .
python3 tools/test_packaged_inventory.py
```

## Telemetry metric definition metadata

[Redfish MetricDefinition v1.3.5](https://redfish.dmtf.org/schemas/v1/MetricDefinition.v1_3_5.json)
defines a metric's declared kind, data type and interpretation metadata. Both
readers preserve `Gauge`, `Decimal`, `Calculated`, the exact unit `Cel`,
explicit false linearity and zero precision, and the second definition's
unknown implementation string. The ordered paginated reads retain the missing
member URI. MoonRedfish distinguishes null/missing and does not apply expansion
defaults. No property selector, calculation operand or metric sample is read.
[GoFish v0.27.0 TelemetryService.MetricDefinitions](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/telemetryservice.go#L292-L299)

```sh
moon test metric_definition_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestTelemetryMetricDefinitionMetadata$' .
python3 tools/test_packaged_inventory.py
```

## Legacy metric value definition links

[Redfish MetricReport v1.5.2](https://redfish.dmtf.org/schemas/v1/MetricReport.v1_5_2.json)
retains the deprecated explicit sample definition link separately from
`MetricId` and `MetricProperty`. Both readers fetch only the legacy URI when
the explicit lookup is called, even when the sample ID name differs from the
resource ID. An explicit unavailable link retains its 404. ID-only,
pointer-only and null link samples do not fetch anything. The snapshot just
prints the declaration, without that optional lookup.
[GoFish v0.27.0 MetricValue.MetricDefinition](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/metricreport.go#L131-L137)

```sh
moon test metric_value_definition_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestExplicitLegacyMetricValueDefinition$' .
python3 tools/test_packaged_inventory.py
```

## Service root event capabilities

[Redfish EventService v1.12.0](https://redfish.dmtf.org/schemas/v1/EventService.v1_12_0.json)
defines the advertised event formats, registry/resource filters, retries and
SSE endpoint. Both readers retain the reported false flag, zero retries,
15-second interval and `Warning` health, and do not connect to an event
stream, inspect subscriptions, send events or contact a destination.
MoonRedfish preserves null entries separately from empty names; the pinned
GoFish string arrays project null entries to empty names.
[GoFish v0.27.0 Service.EventService](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L416-L420)

```sh
moon test event_service_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestServiceRootEventCapabilities$' .
python3 tools/test_packaged_inventory.py
```

## Service root job summary

[Redfish JobService v1.1.0](https://redfish.dmtf.org/schemas/v1/JobService.v1_1_0.json)
defines independent job-service time, enablement, status and document
validation policy. Both readers retain the reported timezone offset,
`false` flag, `Manual` policy and `Warning` health. MoonRedfish also
exposes the declared Jobs URI and distinguishes missing, null and false.
Only the root and job service are requested; no TaskService, jobs, documents,
executors, log or action endpoint is read by this summary.
[GoFish v0.27.0 Service.JobService](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L445-L449)

```sh
moon test job_service_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestServiceRootJobSummary$' .
python3 tools/test_packaged_inventory.py
```

## Existing job progress inventory

[Redfish Job v1.3.0](https://redfish.dmtf.org/schemas/v1/Job.v1_3_0.json)
reports job state and health separately, with progress constrained to 0–100
and independent start and end times. Both readers preserve ordered jobs and
an unavailable member URI. The sample running job reports zero progress,
the completed job reports null, and a vendor-state job omits progress.
MoonRedfish retains those distinctions. Both readers preserve an explicitly
reported 101 without clamping or deriving completion; that value is outside
the Redfish range. MoonRedfish uses its existing nonnegative Int32 contract. Neither
reader follows Tasks, steps or executor links. The packaged snapshot checks
that synthetic request bodies, parameters, headers and messages are not shown.
[GoFish v0.27.0 JobService.Jobs](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/jobservice.go#L166-L173)

```sh
moon test job_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestExistingJobProgressInventory$' .
python3 tools/test_packaged_inventory.py
```

## Service root power equipment summary

[Redfish PowerEquipment v1.2.3](https://redfish.dmtf.org/schemas/v1/PowerEquipment.v1_2_3.json)
defines separate equipment collections and a service-level status. Both
readers retain `OK` health and `Warning` rollup. MoonRedfish exposes six
separate declarations and keeps missing/null states instead of guessing
a collection URI. Both request traces contain only the service root,
the advertised summary and an explicit repeat of that summary. No PDU,
manager, chassis power subsystem or action endpoint is requested.
[GoFish v0.27.0 Service.PowerEquipment](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L476-L480)

```sh
moon test power_equipment_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestServiceRootPowerEquipmentSummary$' .
python3 tools/test_packaged_inventory.py
```

## Service root registry locator metadata

[Redfish MessageRegistryFile v1.1.5](https://redfish.dmtf.org/schemas/v1/MessageRegistryFile.v1_1_5.json)
distinguishes colocated, publication and archive locations. Both readers
keep paginated locator order, the unavailable locator URI, raw `Base.1.20`
and `Acme.Operations.2.3` version text, and language/location identifiers.
Only locator metadata is fetched. Neither reader requests the service-hosted
file, the external publication URI or the archive. No fallback registry,
translation or log-message match is inferred.
[GoFish v0.27.0 Service.Registries](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L489-L496)

```sh
moon test message_registry_files_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestServiceRootRegistryLocatorMetadata$' .
python3 tools/test_packaged_inventory.py
```

## Rack and floor power distribution

[Redfish PowerDistribution v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerDistribution.v1_6_0.json)
defines the reported unit identity and rated apparent capacity in VA.
Both readers retain the two ordered rack PDUs and one unavailable URI
across pages, then read the floor collection separately. Two resources
have the same local ID but are not joined. On 64-bit hosts the synthetic
9,007,199,254,740,993 VA rating is read exactly; zero, null and absent remain
distinct in MoonRedfish. Neither reader fetches metrics, circuits, outlets,
other categories or transfer controls from these reads.
[GoFish v0.27.0 PowerEquipment PDU getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerequipment.go#L115-L143)

The stored rack and floor units share local ID `R1`. The rack record reports tag
`00042`, service label `PDU-A`, part ordinal 0 and rack offset 4 in `EIA_310`.
The floor record reports tag `00017`, service label `PDU-B` and rack offset 0.
The rack unit reports `2024-06-18T07:08:09.120+05:45`, hardware revision `0007-B` and firmware `FW-4.2`.
The floor unit reports a null production date and firmware `FW-8.0` and omits its hardware revision.
The rack unit also reports a user label and a synthetic mixed-case UUID. The floor unit explicitly
reports an empty label and a null UUID. GoFish decodes both floor fields as empty strings.
MoonRedfish distinguishes the empty label, null UUID and omitted properties.
GoFish retains the rack strings and returns empty strings for the floor date and revision. MoonRedfish exposes the two field states separately.
GoFish v0.27.0 decodes its present `PartLocation` with an omitted ordinal as
zero. MoonRedfish preserves that omission as `Missing`. The GoFish read trace
contains only the two selected units. [Location definitions](https://redfish.dmtf.org/schemas/v1/Resource.v1_23_0.json)

```sh
moon test power_distribution_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^(TestDeclaredPDUInventories|TestSavedPDUAssetLocations)$' .
python3 tools/test_packaged_inventory.py
```

## Facility power distribution categories

[Redfish PowerEquipment v1.2.3](https://redfish.dmtf.org/schemas/v1/PowerEquipment.v1_2_3.json)
declares independent electrical-bus, power-shelf, switchgear and transfer-switch
collections. Both readers retain two ordered shelves and one unavailable URI;
three other units use the same local ID but have distinct resource URIs and
reported types. A shelf with no type does not get one from the collection name.
Only listed resources are read, not circuit links, transfer operations or controls.
[GoFish v0.27.0 PowerEquipment](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerequipment.go#L106-L155)

```sh
moon test power_distribution_categories_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDeclaredFacilityDistributionCategories$' .
python3 tools/test_packaged_inventory.py
```

## Power distribution observations

[Redfish PowerDistributionMetrics v1.4.0](https://redfish.dmtf.org/schemas/v1/PowerDistributionMetrics.v1_4_0.json)
defines the reported distribution-unit power, energy and environmental
excerpts. Both readers use owner-provided inline data first, then the
advertised metrics URI on explicit refresh. The synthetic case distinguishes
6,000 VA rated capacity from zero real watts and 125.5 measured apparent VA,
as well as 0.25 kWh and 25.5 lifetime kWh. Sensor URIs stay metadata only;
neither a source sensor nor a metrics reset is requested.
[GoFish v0.27.0 PowerDistribution.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdistribution.go#L362-L366)

```sh
moon test power_distribution_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerDistributionReportedMetrics$' .
python3 tools/test_packaged_inventory.py
```

## Power distribution mains and branches

[Redfish Circuit v1.9.0](https://redfish.dmtf.org/schemas/v1/Circuit.v1_9_0.json)
distinguishes nominal voltage and frequency, rated current and measured
excerpts. Both readers retain ordered mains with one unavailable URI and
a separate branch with the same local ID as an input. `AC200To240V`, 50 Hz
and 16.25 A are reported without conversion. MoonRedfish keeps null, zero
and missing fields separate and does not fill a missing circuit type.
No feeder, subfeed, sensor or control is requested.
[GoFish v0.27.0 PowerDistribution.Branches and Mains](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdistribution.go#L338-L361)

```sh
moon test power_circuit_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerDistributionDeclaredMainsAndBranches$' .
python3 tools/test_packaged_inventory.py
```

## Power distribution feeders and subfeeds

[Redfish PowerDistribution v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerDistribution.v1_6_0.json)
declares independent feeder and subfeed circuit collections. Both readers
retain two paginated feeders and one unavailable URI; the subfeed's locally
matching `B` ID retains its separate URI, zero rating and `Subfeed` type.
A missing type is not inferred. Neither reader resolves other collections,
sensor sources or control endpoints.
[GoFish v0.27.0 PowerDistribution.Feeders](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdistribution.go#L346-L353)
and [Subfeeds](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdistribution.go#L399-L406).

```sh
moon test power_circuit_feeds_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerDistributionDeclaredFeedersAndSubfeeds$' .
python3 tools/test_packaged_inventory.py
```

## Reported circuit measurements

[Redfish Circuit v1.9.0](https://redfish.dmtf.org/schemas/v1/Circuit.v1_9_0.json)
reports electrical measurements separately from nominal voltage, frequency and
rated current. Both readers keep 49.8 Hz measured versus 50 Hz nominal, zero
measured amps versus 16.25 A rated, and the other locally supplied reading
excerpts. The trace contains only the Circuit request. MoonRedfish retains null
and missing readings, does not infer totals from phase data and does not fetch
sensor or reset endpoints.
[GoFish v0.27.0 Circuit](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/circuit.go#L271-L481)

Circuit v1.9.0 and PowerSupplyMetrics v1.2.0 both use four named current excerpts (`Line1`, `Line2`, `Line3`, `Neutral`) and six named voltage excerpts (three line-to-line and three line-to-neutral). The Circuit schema specifies how a three-wire service reports a duplicate of an available scalar sensor. The SDK reads each saved key independently. The synthetic Circuit reports 0 A on Neutral, 397.25 V for Line1–Line2 and 229.5 V for Line1–Neutral. The Circuit also declares 81.25 W and 92.5 VA on Line1–Line2. Its period energy on that pair is 0 kWh while the sensor lifetime is 640.75 kWh. The group uses `SensorPowerExcerpt` and `SensorEnergykWhExcerpt`, the same excerpt definitions as PSU input. The same Circuit reports 475 W, 510 VA, 121.75 period kWh and 3850 lifetime kWh in its scalar excerpts. These totals are independent of phase and PSU readings in the archive. The GoFish test reads that Circuit once. Its value structs yield a nil `Reading` across unavailable states. MoonRedfish preserves absent, null and present excerpts and their reading states.

The saved circuit reports breaker state `Normal`, power state `On` and a pending delayed
transition alongside its 475 W reading. A second GoFish fixture preserves unfamiliar state
strings with an explicit false flag. The MoonRedfish archive view also distinguishes missing
and null flags and retains a reported `On` at zero watts.

The saved circuit is labeled `Demo circuit A`, is designated critical, and names its upstream
supply `Demo feed 02`. A second fixture reports two empty strings and a false designation.
GoFish's value fields also yield these zero values for absent properties. MoonRedfish preserves
an omitted field and an explicit null separately. The read trace contains only the selected circuit.

The same five-wire circuit reports `ThreePhase5Wire`, `AC` and `IEC_60309_516P6`.
Both readers return these designations alongside the nominal `AC400V` and the distinct
397.25 V Line1–Line2 reading. The second circuit reports nominal and measured voltage
and omits all three physical specifications. The MoonRedfish accessors return `Missing` for each.

The saved circuit declares `Total` and four consumer-name slots, including a repeated label and
a null slot. GoFish v0.27.0 decodes a null element in its `[]string` as an empty string.
MoonRedfish preserves the null slot separately from an explicitly empty label.

The saved circuit reports 0% current imbalance and 1.625% voltage imbalance from distinct
sensor URIs. Both readers preserve the two values and source strings. The GoFish trace contains
only the selected circuit URI. A second circuit with line-to-neutral voltage readings but no
imbalance excerpts leaves both percentages unavailable.

```sh
moon test circuit_measurements_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^(TestReportedCircuitMeasurements|TestCircuitPhaseReadings)$' .
python3 tools/test_packaged_inventory.py
```

## Power distribution outlet inventory

[Redfish Outlet v1.4.4](https://redfish.dmtf.org/schemas/v1/Outlet.v1_4_4.json)
separates receptacle class, voltage type, nominal voltage and rated current.
Both readers retain the declared page order and an unavailable member URI.
The first outlet reports `IEC_60320_C13`, `AC230V` and 9.5 A. The second
retains a vendor-specific receptacle name, no nominal voltage and a null
current rating in MoonRedfish. Neither reader follows a circuit or group,
fetches a sensor, derives a rating from a measurement or operates equipment.
[GoFish v0.27.0 PowerDistribution.Outlets](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdistribution.go#L375-L382)

```sh
moon test outlet_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerDistributionDeclaredOutletInventory$' .
python3 tools/test_packaged_inventory.py
```

## Declared circuit outlet topology

[Redfish Circuit v1.9.0](https://redfish.dmtf.org/schemas/v1/Circuit.v1_9_0.json)
and [Outlet v1.4.4](https://redfish.dmtf.org/schemas/v1/Outlet.v1_4_4.json)
define separate outlet and associated branch declarations. Both readers
preserve the unreadable outlet URI when explicitly reading a circuit's
outlets. A readable outlet declares a different branch, which is read only
when requested; its other circuit links stay untouched. The offline snapshot
prints only local declarations and does not request linked outlets or branches.
[GoFish v0.27.0 Circuit.Outlets](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/circuit.go#L624-L628)

```sh
moon test outlet_topology_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestExplicitCircuitOutletTopology$' .
python3 tools/test_packaged_inventory.py
```

## Reported outlet measurements

[Redfish Outlet v1.4.4](https://redfish.dmtf.org/schemas/v1/Outlet.v1_4_4.json)
reports electrical excerpts separately from nominal/rated data. Both readers
retain 227.5 measured V versus an `AC230V` class, zero measured A versus 9.5 A
rated, and the supplied frequency, power and energy. MoonRedfish distinguishes
null and missing from real zero. Neither reader requests a source sensor,
resets metrics or infers state from the excerpts.
[GoFish v0.27.0 Outlet](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/outlet.go#L91-L239)

Outlet v1.4.4 declares four named current excerpts and six named voltage excerpts. The saved five-wire outlet reports 0 A on Line1, 403.5 V between Line1 and Line2, and 230.25 V between Line1 and Neutral. The outlet's scalar excerpts report 38.5 W, 44.25 VA, 0 period kWh and 93.75 lifetime kWh. GoFish reads the outlet once and retains the declared sensor sources. Its value structs yield a nil `Reading` for unavailable excerpts and readings. MoonRedfish retains the availability of each group, conductor pair and reading.

Outlet 7 reports `Line1ToNeutral`, a repeated label, a URI-shaped label and an empty string.
Outlet 8 reports an empty consumer list and omits the electrical context. The saved outlets and
circuit retain independent labels. The GoFish trace contains only the selected resource reads.

The same archive contains two outlets that both report `On`. Outlet 7 reports the label
`Demo outlet 7` and a pending delayed transition. Outlet 8 reports an empty label, a false
transition flag, 0 W and 0% load. GoFish reads only the two selected outlet URIs. Its
transition flag is a Go `bool`; the MoonRedfish archive view distinguishes a reported
false from an omitted property or an explicit null.

```sh
moon test outlet_measurements_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedOutlet(Measurements|Phases|State)$' .
python3 tools/test_packaged_inventory.py
```

## Declared outlet group inventory

[Redfish OutletGroup v1.2.0](https://redfish.dmtf.org/schemas/v1/OutletGroup.v1_2_0.json)
defines outlet and nested-group member declarations separately. Both readers
retain ordered `HardwareDefined` and `UserDefined` groups and an unavailable
URI. The MoonRedfish snapshot reports the first group's own `Warning` health,
two ordered outlet URIs and a separate nested-group URI. No reader expands
members, follows other collections or operates a group.
[GoFish v0.27.0 PowerDistribution.OutletGroups](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdistribution.go#L367-L374)

```sh
moon test outlet_group_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDeclaredOutletGroupMetadata$' .
python3 tools/test_packaged_inventory.py
```

## Declared power distribution redundancy

[Redfish PowerDistribution v1.6.0](https://redfish.dmtf.org/schemas/v1/PowerDistribution.v1_6_0.json)
defines a single mains group and separate distribution group array. Both
readers retain the `Warning` input and `OK` unit health separately, and the
declared distribution group order. MoonRedfish keeps the original member
order without fetching members or using legacy PSU records as a fallback.
Neither reader tests failover, aggregates capacity or operates equipment.
[GoFish v0.27.0 PowerDistribution](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdistribution.go#L79-L129)

```sh
moon test power_distribution_redundancy_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerDistributionDeclaredRedundancy$' .
python3 tools/test_packaged_inventory.py
```

## Swordfish storage service summaries

[Swordfish StorageService v1.7.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageService.v1_7_0.json)
declares service-specific drive, pool and volume collections. Both readers
retain the service's ordered paginated summaries and unavailable URI,
alongside independent health and health rollup. MoonRedfish reports three
collection addresses as metadata only and keeps null distinct from missing.
No root/system storage, subordinate devices, exports, policy or provisioning
endpoint is requested.
[GoFish v0.27.0 Service.StorageServices](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L523-L530)

```sh
moon test storage_service_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestServiceRootSwordfishStorageMetadata$' .
python3 tools/test_packaged_inventory.py
```

## Swordfish service drives and volumes

[Swordfish StorageService v1.7.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageService.v1_7_0.json)
defines separately advertised physical drives and logical volumes. Both
readers retain two paginated drives and one unavailable URI. The logical
volume and first physical drive share local ID `disk0` but have distinct
URIs and capacities. RAID type and logical volume type remain independent.
The MoonRedfish example shows exact values for the synthetic sizes, without
changing the existing `Double` capacity contract. Neither reader follows
storage subsystem, pool, volume member, metrics or action links here.
[GoFish v0.27.0 StorageService.Drives](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L355-L362)
and [Volumes](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L441-L448).

```sh
moon test storage_service_media_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSwordfishServiceScopedDrivesAndVolumes$' .
python3 tools/test_packaged_inventory.py
```

## Swordfish storage pool capacities

[Swordfish StoragePool v1.9.2](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_2.json)
and [Capacity](https://redfish.dmtf.org/schemas/swordfish/v1/Capacity.json)
define an optional pool capacity with independent data, metadata and snapshot
categories. The synthetic collection returns two paginated pools and one
unavailable pool URI. In both readers the data counts `9007199254740993`
and `9007199254740992` remain distinct; the reported guarantee is zero.
MoonRedfish also distinguishes null from omitted categories and values.
Its packaged snapshot shows the separate reported categories using smaller
synthetic counts. Neither inventory derives usage, follows backing links or
allocates capacity. [GoFish v0.27.0 StorageService.StoragePools](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L428-L436).

```sh
moon test storage_pool_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSwordfishStoragePoolReportedCapacity$' .
python3 tools/test_packaged_inventory.py
```

## Swordfish pool allocated volumes

[Swordfish StoragePool v1.9.2](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_2.json)
specifies a read-only `AllocatedVolumes` collection reference. Both the
MoonRedfish reader and [GoFish v0.27.0 AllocatedVolumes](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L451-L457)
read two volumes over two pages and retain the HTTP 404 member URI. The
first volume is also declared service-wide, but inclusion in the pool list
comes from the pool's declaration rather than a guessed path or matching
local identifier. Capacity and layout are the reported volume fields. A
missing or null link does not trigger a read; the MoonRedfish accessor
distinguishes these states. No parent, allocated pool, drive, or volume
action is queried.

```sh
moon test storage_pool_volumes_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSwordfishPool(AllocatedVolumes|VolumesDoNotInferDeclaration)$' .
python3 tools/test_packaged_inventory.py
```

## Swordfish pool reported metrics

[Swordfish StoragePoolMetrics v1.1.0](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePoolMetrics.v1_1_0.json)
specifies four nullable integer lifetime I/O error counts and three current
integer savings fields in bytes. [GoFish v0.27.0 StoragePool.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L467-L470)
and MoonRedfish both return an expanded reading once before fetching the
link. The pinned 64-bit check preserves counts `9007199254740993` and
`9007199254740992`. The current savings are not added or interpreted as
usable capacity. This batch does not type the three count fields defined as
Swordfish `number` but GoFish `*int`; they remain in raw JSON. The nested
I/O statistics are verified separately below.
It does not substitute older pool-level statistics or invoke any action.

```sh
moon test storage_pool_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSwordfishPool(ReportedMetrics|InlineReportedMetrics)$' .
python3 tools/test_packaged_inventory.py
```

## Swordfish pool I/O statistics

[Swordfish IOStatistics v1.0.4](https://redfish.dmtf.org/schemas/swordfish/v1/IOStatistics.v1_0_4.json)
defines request and transfer totals since the last reset or wrap, alongside
text durations. MoonRedfish and [GoFish v0.27.0 IOStatistics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/iostatistics.go#L12-L45)
retain the difference between `9007199254740993` requests and
`9007199254740992` KiB on the pinned 64-bit comparison. Both retain the
duration spelling `PT1H3.125S` and `PT0S`; missing and null fields
remain distinct in MoonRedfish. The independent MoonRedfish accessor
makes no further request and does not replace malformed or omitted
statistics with older pool-level fields. Neither test resets anything
or computes throughput or elapsed periods from these counters.

```sh
moon test storage_pool_io_statistics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSwordfishPoolIOStatistics$' .
python3 tools/test_packaged_inventory.py
```

## Swordfish volume reported metrics

[SNIA Swordfish 1.2.8 §9.5.42, VolumeMetrics 1.2.0](https://www.snia.org/sites/default/files/technical-work/swordfish/release/v1.2.8/html/Specification/Swordfish_v1.2.8_Specification.html)
defines separate lifetime I/O errors, current byte savings and optional
I/O statistics for a volume. Both readers follow the selected RAID1
volume's explicit link and return already expanded metrics once before a
linked read. [GoFish v0.27.0 Volume.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1088-L1091).
The 64-bit comparison retains the integer error/savings values
`9007199254740993` and `9007199254740992`. Observed I/O totals are in
requests and KiB, and duration strings are not converted. The four counts
defined as Swordfish `number` but GoFish `*int` remain in raw JSON. The
metrics reader does not read drives or pools, consult deprecated
volume-level statistics, or trigger a consistency check.

```sh
moon test volume_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSwordfishVolume(ReportedMetrics|InlineMetrics)$' .
python3 tools/test_packaged_inventory.py
```

## Compute storage pool inventory

[DMTF Storage v1.19.0](https://redfish.dmtf.org/schemas/v1/Storage.v1_19_0.json)
allows a storage subsystem to declare its own `StoragePools` collection.
Both MoonRedfish and [GoFish v0.27.0 Storage.StoragePools](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storage.go#L780-L786)
use the advertised path, return two readable pools over two pages and retain
the unavailable member's full URI. Missing or null declarations cause no
lookup, even when there are volume or other pool references. The packaged
inventory displays subsystem and service pools with the same short ID
under their distinct owning paths, with independent health and capacities.
No capacity allocation, membership reads or discovery beyond these
advertised collections are involved.

```sh
moon test storage_subsystem_pools_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestComputeStorage(DeclaredPools|MissingDeclaredPools)$' .
python3 tools/test_packaged_inventory.py
```

## Compute storage reported metrics

[DMTF StorageMetrics v1.0.0](https://redfish.dmtf.org/schemas/v1/StorageMetrics.v1_0_0.json)
describes a storage subsystem's current byte savings and optional I/O
statistics. [GoFish v0.27.0 Storage.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storage.go#L762-L765)
and MoonRedfish read the declared resource independently of volumes, pools
and storage services, using a supplied expanded result once. The 64-bit
comparison retains `9007199254740993` saved bytes and `9007199254740992`
I/O requests, distinct from the reported transfer in KiB and duration text.
MoonRedfish leaves `StateChangeCount` raw because DMTF defines `number`
while GoFish uses `*int`. No values are combined and no reset is invoked.

```sh
moon test storage_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestComputeStorage(ReportedMetrics|InlineMetrics)$' .
python3 tools/test_packaged_inventory.py
```

## Swordfish storage service reported metrics

[SNIA Swordfish 1.2.8 §9.5.38, StorageServiceMetrics 1.1.0](https://snia.org/sites/default/files/technical-work/swordfish/release/v1.2.8/html/Specification/Swordfish_v1.2.8_Specification.html)
defines current byte savings and optional I/O totals at service scope. Both
MoonRedfish and [GoFish v0.27.0 StorageService.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L397-L400)
read the explicit service metrics and use a supplied expanded observation
once before the link. The paired 64-bit fixture preserves
`9007199254740993` saved bytes, `9007199254740992` read KiB, and the
unmodified duration `PT3.25S`. This is the service's own reading, not
an estimate from subordinate resources. The reader does not fetch pools,
volumes or storage subsystems, derive throughput or perform a reset.

```sh
moon test storage_service_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSwordfishStorageService(ReportedMetrics|InlineMetrics)$' .
python3 tools/test_packaged_inventory.py
```

## Chassis network adapter reported metrics

[DMTF NetworkAdapterMetrics v1.1.0](https://redfish.dmtf.org/schemas/v1/NetworkAdapterMetrics.v1_1_0.json)
defines nullable utilization percentages and separate integer adapter,
unicast, multicast and NC-SI totals. Both MoonRedfish and
[GoFish v0.27.0 NetworkAdapter.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/networkadapter.go#L244-L247)
follow the selected chassis adapter's explicit declaration and use an
available expanded result once. The paired 64-bit test preserves reported
RX bytes `9007199254740993` and TX bytes `9007199254740992` with
independent NC-SI totals. The MoonRedfish tests distinguish zero, missing and
null. No port or function is visited and no offered counter reset is run.

```sh
moon test network_adapter_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^(TestChassisDeclaredNetworkAdapterMetrics|TestNetworkAdapterInlineMetrics)$' .
python3 tools/test_packaged_inventory.py
```

## Chassis network device function inventory

[DMTF NetworkDeviceFunction v1.11.1](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunction.v1_11_1.json)
defines configured technology, advertised capabilities, enabled state,
health and SR-IOV availability. MoonRedfish and
[GoFish v0.27.0 NetworkAdapter.NetworkDeviceFunctions](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/networkadapter.go#L249-L255)
read two functions over two advertised pages and retain the unavailable
member's full URI. Both retain unknown technology strings and reported zero
virtual functions. MoonRedfish preserves null capability entries and
distinguishes false, null and missing booleans; the pinned Go model uses
empty strings and false for null/omitted values of its nonpointer types.
Ports, PCIe functions, metrics, protocol configuration and actions are
outside the selected view and are not automatically followed.

```sh
moon test network_device_function_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkAdapter(DeclaredFunctions|MissingFunctions)$' .
python3 tools/test_packaged_inventory.py
```

## Network function reported metrics

[DMTF NetworkDeviceFunctionMetrics v1.2.0](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunctionMetrics.v1_2_0.json)
defines reported traffic, queue depth percentages and independently
observed full and empty queue properties for a specific function.
[GoFish v0.27.0 NetworkDeviceFunction.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/networkdevicefunction.go#L356-L359)
and MoonRedfish use a supplied expanded result once before resolving its
declared link. Both retain the distinct 64-bit RX/TX counts
`9007199254740993` and `9007199254740992`. MoonRedfish distinguishes
false, missing and null queue flags where the Go boolean collapses them.
The protocol-specific Ethernet/Fibre Channel objects remain raw; neither
reader consults adapter totals or a port, computes rates, or runs a reset.

```sh
moon test network_device_function_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkFunction(DeclaredMetrics|InlineMetrics)$' .
python3 tools/test_packaged_inventory.py
```

## Physical port reported metrics

[DMTF PortMetrics v1.8.1](https://redfish.dmtf.org/schemas/v1/PortMetrics.v1_8_1.json)
defines nullable integer receive/transmit byte and error totals per port.
MoonRedfish and [GoFish v0.27.0 Port.Metrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/port.go#L746-L749)
follow its explicit Metrics declaration and can use provided expanded
data once. The paired 64-bit fixture keeps `9007199254740993` RX bytes
distinct from `9007199254740992` TX bytes. Zero means a reported zero;
MoonRedfish preserves null and omitted values separately. Nested protocol
metrics are not included in this view. Neither reader fetches the port's
interfaces, other owner metrics or any reset target.

```sh
moon test port_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^(TestDeclaredPhysicalPortMetrics|TestPhysicalPortInlineMetrics)$' .
python3 tools/test_packaged_inventory.py
```

## Physical port networking counters

[DMTF PortMetrics v1.8.1 Networking](https://redfish.dmtf.org/schemas/v1/PortMetrics.v1_8_1.json)
defines independent nullable frame, discard and receive FCS error counts.
MoonRedfish and [GoFish v0.27.0 Networking](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/portmetrics.go#L313-L424)
retain `9007199254740993` receive frames and `9007199254740992` transmit
frames in the pinned 64-bit comparison. Both preserve the separately
reported total errors and FCS/discard readings. MoonRedfish distinguishes
absent, null and empty nested Networking values; malformed nested
observations don't invalidate the base counters. The accessor performs
no additional request, no inference or reset. Other nested counters,
including RDMA, remain raw in this batch.

```sh
moon test port_networking_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedPortNetworkingCounters$' .
python3 tools/test_packaged_inventory.py
```

## Reported port transceiver totals

[DMTF PortMetrics v1.8.1 Transceivers](https://redfish.dmtf.org/schemas/v1/PortMetrics.v1_8_1.json)
specifies power in mW, TX bias current in mA, supply voltage in V and
wavelength as optional nm text. MoonRedfish and
[GoFish v0.27.0 Transceiver](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/portmetrics.go#L472-L503)
retain original array order, fractional measurements and wavelength
`01310.0`. The MoonRedfish view distinguishes missing values, explicit
null and reported zero. It decodes the already reported nested array,
does not visit transceiver links, and does not derive totals or
convert units from lane observations.

```sh
moon test port_transceiver_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedPortTransceiverTotals$' .
python3 tools/test_packaged_inventory.py
```

## Reported port transceiver lanes

[DMTF PortMetrics v1.8.1 TransceiverLaneMetrics](https://redfish.dmtf.org/schemas/v1/PortMetrics.v1_8_1.json)
defines each transceiver's `ByLane` array, a nonnegative `LaneId` and
per-lane mW/mA observations. MoonRedfish and
[GoFish v0.27.0 TransceiverLaneMetrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/portmetrics.go#L505-L528)
retain lane `0` separately on two transceivers, without sorting or mixing
totals. The 64-bit comparison retains the largest unsigned decoding
boundary; this synthetic value is not a claim about physical lane counts.
MoonRedfish distinguishes missing/null IDs and validates lanes separately
from totals, rejecting an oversized or already-rounded integer. No lane
or transceiver is separately requested or configured.

```sh
moon test port_transceiver_lanes_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedPortTransceiverLanes$' .
python3 tools/test_packaged_inventory.py
```

## Network adapter and port environment metrics

The [NetworkAdapter v1.14.0](https://redfish.dmtf.org/schemas/v1/NetworkAdapter.v1_14_0.json)
and [Port v1.18.0](https://redfish.dmtf.org/schemas/v1/Port.v1_18_0.json)
schemas separately declare EnvironmentMetrics links. Pinned GoFish
[NetworkAdapter.EnvironmentMetrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/networkadapter.go#L239-L242)
and [Port.EnvironmentMetrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/port.go#L741-L744)
resolve the owning resource; the shared MoonRedfish decoder retains
each owner's temperature and power. The paired synthetic results are
49.75 °C and 8.5 W, and 43.25 °C and 1.25 W, respectively. The common
sensor URI in the excerpts remains data, not a GET. The MoonRedfish
fixture also checks owner-scoped inline results and that missing/null
links request nothing. Neither reader uses specialized traffic metrics,
chassis readings or control actions as part of this navigation.

```sh
moon test component_environment_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestComponentEnvironmentMetrics$' .
python3 tools/test_packaged_inventory.py
```

## Network function declared port assignment

[DMTF NetworkDeviceFunction v1.11.1](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunction.v1_11_1.json)
places the current modern Port assignment in `Links.PhysicalNetworkPortAssignment`.
The [pinned GoFish v0.27.0 getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/networkdevicefunction.go#L330-L336)
and MoonRedfish read only that exact URI when called explicitly. The
fixture includes a different port with the same short ID and an expanded
assignment whose link status differs from the GET response; the getter
reports the selected GET response. No legacy top-level, `NetworkPort`,
assignable-port, PCIe or metrics link is used for this read. The example
prints the assignment declaration without issuing the additional GET.

```sh
moon test network_function_assigned_port_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkFunction(DeclaredAssignedPort|NoAssignedPortFallback)$' .
python3 tools/test_packaged_inventory.py
```

## Network function declared PCIe association

[DMTF NetworkDeviceFunction v1.11.1](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunction.v1_11_1.json)
defines one `Links.PCIeFunction` association. MoonRedfish and
[GoFish v0.27.0 PCIeFunction](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/networkdevicefunction.go#L322-L328)
read the advertised full URI, not another PCIe function with the same
short ID or a competing top-level reference. The network and PCIe
function both report ID `0` on different resource paths; only the link
establishes this association. The read does not open drive, port or
reverse network-function links. The example prints the declaration
without a duplicate resource request.

```sh
moon test network_function_pcie_assignment_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkFunction(DeclaredPCIeAssociation|NoPCIeAssociationFallback)$' .
python3 tools/test_packaged_inventory.py
```

## PCIe function declared network devices

[DMTF PCIeFunction v1.7.0](https://redfish.dmtf.org/schemas/v1/PCIeFunction.v1_7_0.json)
defines the direct `Links.NetworkDeviceFunctions` array.
[GoFish v0.27.0 PCIeFunction.NetworkDeviceFunctions](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciefunction.go#L278-L281)
and MoonRedfish return two readable functions in declared order with full
URIs, equal short IDs and a preserved HTTP 404 for the intervening member.
One function links back, but its reverse declaration is not followed
or required. Missing, null or empty lists do not request an adapter or
other resources. The inventory example shows the declarations only.

```sh
moon test pcie_function_network_devices_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPCIeFunction(DeclaredNetworkDevices|MissingNetworkDevices)$' .
python3 tools/test_packaged_inventory.py
```

## PCIe device declared remote ports

[DMTF PCIeDevice v1.21.0](https://redfish.dmtf.org/schemas/v1/PCIeDevice.v1_21_0.json)
defines `Links.ConnectedPCIePorts` as a read-only array of remote Port URIs.
[GoFish v0.27.0 ConnectedPCIePorts](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciedevice.go#L313-L316)
and MoonRedfish read those declared members only. They retain two different
full paths with short ID `0`, their independent link states and a 404 for
the intervening port. Missing or null links do not fall back to a switch
or other resource. The sample shows one advertised port's reported
link and speed without enumerating the fabric.

```sh
moon test pcie_device_connected_ports_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPCIeDevice(DeclaredRemotePorts|NoRemotePortFallback)$' .
python3 tools/test_packaged_inventory.py
```

## Modern PCIe device slot metadata

[DMTF PCIeDevice v1.21.0](https://redfish.dmtf.org/schemas/v1/PCIeDevice.v1_21_0.json)
places slot metadata directly on the device record and represents an
empty location with reported `Status.State=Absent`.
[GoFish v0.27.0 Slot](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciedevice.go#L678-L708)
and MoonRedfish retain both a populated and an empty location, the
service labels and separate slot capability and negotiated device
interface. The sample shows Gen5/16 for the slot and Gen4/8 in use.
MoonRedfish distinguishes hotplug false, null and missing; those are
reported properties, not advice to remove or install components.
Decoding the embedded slot makes no additional request and does not
consult the deprecated chassis PCIeSlots resource.

```sh
moon test pcie_device_slot_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedPCIeDeviceSlots$' .
python3 tools/test_packaged_inventory.py
```

## PCIe device reported environment

[DMTF PCIeDevice v1.21.0](https://redfish.dmtf.org/schemas/v1/PCIeDevice.v1_21_0.json)
specifies a distinct EnvironmentMetrics link.
[GoFish v0.27.0 EnvironmentMetrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciedevice.go#L344-L347)
and MoonRedfish read the advertised card temperature (46.25 °C) and power
(14.5 W) without consulting the chassis, port, interface speed or source
sensor. The MoonRedfish fixture also verifies that absent or explicit
null links cause no request and supplied expanded data is used once.
The sample displays the reading separately from slot/negotiated values.

```sh
moon test component_environment_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestComponentEnvironmentMetrics$' .
python3 tools/test_packaged_inventory.py
```

## Physical port PCIe transaction counters

[DMTF PortMetrics v1.8.1](https://redfish.dmtf.org/schemas/v1/PortMetrics.v1_8_1.json)
references [PCIeDevice v1.21.0 PCIeMetrics](https://redfish.dmtf.org/schemas/v1/PCIeDevice.v1_21_0.json)
for the nested PCIe bytes, packet counts and credit/tag drops.
MoonRedfish and [GoFish v0.27.0 PCIeMetrics](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciedevice.go#L630-L676)
preserve `9007199254740993` bytes and the distinct `9007199254740992`
packet count on the 64-bit comparison. These observations are not
combined with the general RX/TX fields or the separate PCIeErrors object.
Malformed nested data is validated independently in MoonRedfish. Only
the advertised PortMetrics resource is read; no transaction, reset or
extra topology read occurs.

```sh
moon test port_pcie_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedPortPCIeCounters$' .
python3 tools/test_packaged_inventory.py
```

## Physical port PCIe reliability counters

[DMTF PortMetrics v1.8.1](https://redfish.dmtf.org/schemas/v1/PortMetrics.v1_8_1.json)
references [PCIeDevice v1.21.0 PCIeErrors](https://redfish.dmtf.org/schemas/v1/PCIeDevice.v1_21_0.json)
for distinct link error, recovery and replay counters.
[GoFish v0.27.0 PCIeErrors](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciedevice.go#L492-L569)
and MoonRedfish preserve `9007199254740993` correctable errors and
`9007199254740992` replays on the 64-bit fixture, independently of
general RX errors and credit drops. MoonRedfish keeps nested absence/null
and validates optional errors separately. The model does not interpret
a cause, reset counters or make any additional request.

```sh
moon test port_pcie_errors_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedPortPCIeReliabilityCounters$' .
python3 tools/test_packaged_inventory.py
```

## Manager reported diagnostic summary

[DMTF ManagerDiagnosticData v1.2.3](https://redfish.dmtf.org/schemas/v1/ManagerDiagnosticData.v1_2_3.json)
describes manager-reported observations, not inputs to alert or action
decisions. MoonRedfish and [GoFish v0.27.0 ManagerDiagnosticData](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manager.go#L872-L875)
read the manager's declared resource, using an expanded observation once
when supplied. The paired 64-bit fixture keeps fractional seconds and
`9007199254740993` KiB distinct. MoonRedfish preserves null, missing
and zero boot stages without computing a total. The example checks that
a synthetic command-line marker is not printed. No log, process targets,
alerts or reset operations are included.

```sh
moon test manager_diagnostic_data_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestManager(ReportedDiagnosticSummary|InlineDiagnosticSummary)$' .
python3 tools/test_packaged_inventory.py
```

## Manager reported memory and ECC

[DMTF ManagerDiagnosticData v1.2.3](https://redfish.dmtf.org/schemas/v1/ManagerDiagnosticData.v1_2_3.json)
defines separate manager-memory bytes and ECC counters. The
[GoFish v0.27.0 fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/managerdiagnosticdata.go#L138-L169)
and MoonRedfish retain `9007199254740993` total and
`9007199254740992` available bytes, and independent 3/0 correctable
and uncorrectable counts. A null used-byte observation is not inferred
from other fields. MoonRedfish validates memory and ECC independently,
without consulting a host, adding a request or interpreting the figures
as alerts or actions.

```sh
moon test manager_diagnostic_memory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestManagerReportedMemoryAndECCSummary$' .
python3 tools/test_packaged_inventory.py
```

## Manager reported processor and bus summary

[DMTF ManagerDiagnosticData v1.2.3](https://redfish.dmtf.org/schemas/v1/ManagerDiagnosticData.v1_2_3.json)
describes manager-level CPU shares and per-entry I²C counters.
[GoFish v0.27.0 ManagerDiagnosticData](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/managerdiagnosticdata.go)
and MoonRedfish retain `0` and `12.5` percent as independent reported
values. Same-label bus entries remain ordered and separate; the pinned
64-bit check preserves counts `9007199254740993` and `9007199254740992`.
MoonRedfish validates the optional CPU and bus sections independently.
No extra GET, bus request, per-process interpretation or automated
decision is involved.

```sh
moon test manager_diagnostic_processor_bus_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestManagerReportedProcessorAndBusSummary$' .
python3 tools/test_packaged_inventory.py
```

## Manager declared systems and chassis

[DMTF Manager v1.24.0](https://redfish.dmtf.org/schemas/v1/Manager.v1_24_0.json)
specifies two separate arrays under `Links` for managed computer systems and
managed chassis, distinct from `ManagerInChassis`.
[GoFish v0.27.0](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manager.go#L786-L804)
and MoonRedfish read only the requested direct array and keep its readable
member order and a failed system's complete URI. A system and chassis that
share a short ID stay separate. Missing and null are exposed separately by
the MoonRedfish URI accessors and issue no request; the pinned Go getters
return empty for either state. The snapshot displays declarations without
traversing them. These checks do not infer a link in either direction.

```sh
moon test manager_inventory_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestManager(DeclaredInventoryAssociations|NoInferredInventoryAssociations)$' .
python3 tools/test_packaged_inventory.py
```

## Manager physical chassis placement

[DMTF Manager v1.24.0](https://redfish.dmtf.org/schemas/v1/Manager.v1_24_0.json)
and [DMTF Chassis v1.27.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_27_0.json)
define separate declarations for a manager's physical location and managers
physically present in a chassis. The pinned [GoFish manager getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manager.go#L811-L817)
and [GoFish chassis getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L896-L899)
and MoonRedfish read only the selected declaration. Neither direction is
inferred from the other, `ManagerForChassis`, or `ManagedBy`. With an absent
middle URI, readable contained managers keep declaration order and the
error identifies that URI. MoonRedfish URI accessors distinguish missing
from null without fetching peers; the snapshot labels both directions
without making extra requests.

```sh
moon test manager_physical_location_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestManager(ExplicitPhysicalLocation|DoesNotInferPhysicalLocation)$' .
python3 tools/test_packaged_inventory.py
```

## System and chassis managing peers

[DMTF ComputerSystem v1.25.0](https://redfish.dmtf.org/schemas/v1/ComputerSystem.v1_25_0.json)
and [DMTF Chassis v1.27.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_27_0.json)
define each resource's declared `Links.ManagedBy` array. MoonRedfish and
[GoFish system](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/computersystem.go#L1396-L1400)
and [chassis](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L891-L895)
readers retain separate declaration order and a middle manager's 404 by
full URI, without reading diagnostics, physical placement or reverse
associations. Missing, null and explicitly empty arrays issue no GET;
the MoonRedfish URI view distinguishes the three. The packaged report
prints only each resource's own declaration.

```sh
moon test resource_managing_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(SystemAndChassisDeclareManagingPeers|ManagingPeersDoNotUsePhysicalLocation)$' .
python3 tools/test_packaged_inventory.py
```

## Direct chassis enclosure links

[DMTF Chassis v1.27.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_27_0.json)
separately defines the `Links.ContainedBy` singleton and `Links.Contains`
array. The pinned [GoFish chassis getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L839-L850)
and MoonRedfish only read the selected direct declaration. The parent is
not a URI prefix; a failed middle child is retained by exact URI while
the other children keep order. There is no grandparent, grandchild,
facility or reciprocal inference. Missing/null are distinguishable in
the MoonRedfish URI view, and the report labels optional declarations
without an extra request. No link mutation is included.

```sh
moon test chassis_enclosure_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestChassis(DeclaredDirectParentAndChildren|NoInferredEnclosureFromURIOrFacility)$' .
python3 tools/test_packaged_inventory.py
```

## Chassis directly contained systems

[DMTF Chassis v1.27.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_27_0.json)
describes systems directly contained in the declaring chassis.
[DMTF ComputerSystem v1.25.0](https://redfish.dmtf.org/schemas/v1/ComputerSystem.v1_25_0.json)
describes physical chassis associations from the system side; those are
not a replacement for the chassis's own list. MoonRedfish and the pinned
[GoFish chassis getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L829-L833)
read only declared systems, keep their order and report a 404 by full URI.
No child, related system or reverse association is followed. The snapshot
labels direct enclosure and declarations sourced from each system
separately, with no extra read.

```sh
moon test chassis_contained_systems_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestChassis(DirectlyContainedSystems|AbsentSystemsDoNotOpenChildren)$' .
python3 tools/test_packaged_inventory.py
```

## Declared facility collection summary

[DMTF ServiceRoot v1.19.0](https://redfish.dmtf.org/schemas/v1/ServiceRoot.v1_19_0.json)
advertises the Facilities collection, whose selected identity, type and
status follow [DMTF Facility v1.4.0](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_0.json).
MoonRedfish and the pinned [GoFish service-root getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L429-L436)
preserve member order across a declared continuation and a middle member's
404. The typed view keeps reported health, rollup and state independent and
does not translate unknown type strings. MoonRedfish distinguishes missing
and explicit null. The pinned [direct and collection reads](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/facility.go#L147-L156)
pair with reads of already known URIs. Neither the fixture nor the example
opens equipment, environment metrics, or power domains as part of the summary.

[Facility v1.4.2](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_2.json) uses the common
Redfish `Location` object. The saved floor reports service label `FLOOR-02` and context
`Demo wing B`. The room omits its location even though the linked floor, chassis and rack PDU
each report one. The annex reports null. GoFish's value struct yields empty strings in both
unavailable cases. MoonRedfish preserves the outer field state and the two selected subfields.

```sh
moon test facility_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(DeclaredFacilityCollectionSummary|MissingServiceFacilitiesDoesNotFallback|SavedFacilityLocation)$' .
python3 tools/test_packaged_inventory.py
```

## Facility and chassis placement

[DMTF Chassis v1.27.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_27_0.json)
declares the immediate facility separately from a parent chassis; the
[DMTF Facility v1.4.0](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_0.json)
chassis array is separate from its contained facilities. MoonRedfish and
the pinned [chassis getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L878-L884)
and [facility getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/facility.go#L171-L175)
only read the requested direction and retain readable order and a middle
chassis 404 by full URI. The two directions are never used to fill one
another, nor do they imply traversals through parent chassis or child
facilities. The example shows an explicit rack declaration and does
not assign a facility to the rack's child implicitly.

```sh
moon test facility_chassis_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFacility(AndChassisDeclarePlacementSeparately|LinksDoNotFollowParentOrDescendantFallbacks)$' .
python3 tools/test_packaged_inventory.py
```

## Facility and outdoor environment readings

[DMTF Facility v1.4.0](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_0.json)
defines independent facility `EnvironmentMetrics` and outdoor `AmbientMetrics`.
MoonRedfish and the [pinned GoFish getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/facility.go#L226-L234)
read only the selected resource. An already expanded outdoor reading is
consumed once before a later explicit read follows its declared URI. The
fixture keeps `25.75` °C and `40.5` percent scoped to the facility and zero
and `-1.25` °C scoped to outdoor readings. The MoonRedfish view distinguishes
null and absent humidity, and neither implementation follows the reported
source sensor or uses one scope to fill the other. The example labels both.

```sh
moon test facility_environment_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFacility(SeparateEnvironmentAndAmbientMetrics|MetricsDoNotUseOtherScopeAsFallback)$' .
python3 tools/test_packaged_inventory.py
```

## Facility power domain summaries

[DMTF Facility v1.4.0](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_0.json)
declares a separate DCIM [PowerDomain v1.2.2](https://redfish.dmtf.org/schemas/v1/PowerDomain.v1_2_2.json)
collection. MoonRedfish and the pinned [GoFish collection getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/facility.go#L236-L242)
read only that declared collection, preserving order through continuation
and a 404 by full URI. Identity and status do not imply a link to devices
or a summary of their health. Known-URI reads pair with the
[pinned direct and collection reads](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdomain.go#L79-L88).
The fixture retains the reported vendor state and shows separate health,
rollup and state. Neither test reads the domain's distribution equipment
or changes any power settings.

```sh
moon test power_domain_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFacility(DeclaredPowerDomainCollection|AbsentPowerDomainsDoesNotFallback)$' .
python3 tools/test_packaged_inventory.py
```

## Power domain rack and floor PDU declarations

[DMTF PowerDomain v1.2.2](https://redfish.dmtf.org/schemas/v1/PowerDomain.v1_2_2.json)
declares separate direct `Links.RackPDUs` and `Links.FloorPDUs` arrays.
MoonRedfish and the pinned [GoFish readers](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdomain.go#L95-L114)
keep same-ID devices separate by URI and retain readable ordering and
a 404 by its declared URI. They do not substitute service-wide results
or infer a missing equipment type. URI accessors keep missing and null
distinct. No PDU metric, circuit, outlet or other domain equipment is
opened by this read. The snapshot prints role-specific declarations only.

```sh
moon test power_domain_pdu_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerDomain(DeclaredRackAndFloorPDUs|NoFallbackPDUInventory)$' .
python3 tools/test_packaged_inventory.py
```

## Power domain distribution role declarations

[DMTF PowerDomain v1.2.2](https://redfish.dmtf.org/schemas/v1/PowerDomain.v1_2_2.json)
and the [pinned GoFish getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdomain.go#L90-L124)
separate electrical buses, power shelves, switchgear and transfer switches.
MoonRedfish retains a middle bus's 404 and order of remaining buses,
observes zero and null capacity separately, and does not infer a missing
equipment type. Identical short IDs remain scoped by URI. It distinguishes
missing, null and empty arrays without following any other declared role,
manager or the device's circuits. The snapshot displays the recorded role
and address only; no power operation is included.

```sh
moon test power_domain_distribution_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestPowerDomain(DeclaredDistributionRoles|MissingDistributionRolesDoNotFallback)$' .
python3 tools/test_packaged_inventory.py
```

## Facility and power domain managing peers

[DMTF Facility v1.4.0](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_0.json)
and [DMTF PowerDomain v1.2.2](https://redfish.dmtf.org/schemas/v1/PowerDomain.v1_2_2.json)
define independent `Links.ManagedBy` arrays. MoonRedfish and the
[pinned facility getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/facility.go#L201-L205)
and [domain getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/powerdomain.go#L100-L104)
retain available manager order and a middle 404 by full URI. An absent
domain declaration is never inherited from its facility. A summary read
does not follow diagnostic, equipment or action links; the offline report
prints only the declared manager addresses without fetching them.

```sh
moon test facility_domain_manager_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(FacilityAndPowerDomainDeclareManagingPeers|PowerDomainDoesNotInheritFacilityManagers)$' .
python3 tools/test_packaged_inventory.py
```

## Direct facility enclosure links

[DMTF Facility v1.4.0](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_0.json)
declares an optional direct facility parent and an independent child array.
MoonRedfish and the [pinned GoFish getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/facility.go#L163-L180)
visit only the selected direct declarations, keeping readable child order
and a middle 404 by full URI. The read neither follows a grandparent,
grandchild, or chassis nor derives relationships from URI layout or a
reverse declaration. The snapshot only displays reported placement.

```sh
moon test facility_enclosure_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFacility(DeclaredImmediateParentAndChildren|DoesNotInferParentOrChildren)$' .
python3 tools/test_packaged_inventory.py
```

## Facility declared cooling equipment

[DMTF Facility v1.4.0](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_0.json)
defines separate direct `CDUs`, `CoolingLoops`, and `ImmersionUnits` arrays.
MoonRedfish and the pinned [GoFish facility getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/facility.go#L158-L200)
preserve a failed CDU's full URI, readable order and scope for a CDU and
immersion unit sharing a short ID. A missing equipment type stays absent;
the cooling loop keeps an observed zero percent. The URI view distinguishes
missing, null and empty arrays. No global collection, descendant facility,
pump or other nested component is read by these getters. The snapshot
shows the declared links without reading their equipment twice.

```sh
moon test facility_cooling_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFacility(DeclaredCoolingRoles|NoFallbackCoolingRoles)$' .
python3 tools/test_packaged_inventory.py
```

## Facility declared distribution equipment

[DMTF Facility v1.4.0](https://redfish.dmtf.org/schemas/v1/Facility.v1_4_0.json)
defines six separate direct power distribution role arrays. MoonRedfish
and the [pinned GoFish getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/facility.go#L186-L225)
read only the selected list, keeping full URI identities for devices
with equal short IDs, available rack order and a middle 404. Equipment
type is not inferred, and missing, null and empty lists do not fall back
to power domain or global equipment. The snapshot shows deliberately
different rack and shelf declarations at the facility and domain levels.
These reads do not open metrics, circuits, outlets or actions.

```sh
moon test facility_power_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFacility(DeclaredDistributionEquipment|PowerRolesDoNotFallbackToDomainInventory)$' .
python3 tools/test_packaged_inventory.py
```

## Chassis contained distribution and supplying outlets

[DMTF Chassis v1.27.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_27_0.json)
distinguishes a contained `Links.PowerDistribution` resource from
supplying `Links.PowerOutlets`. MoonRedfish and the
[pinned GoFish getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L901-L913)
read only each declaration's own targets. The readable outlet order
and exact URI of a middle 404 remain intact; matching IDs on different
distribution units stay distinct. The fixture does not substitute
`PoweredBy` or follow the parent when `PoweredByParent` is true.
No outlet/circuit traversal of the contained unit or power action
is part of either read. The snapshot keeps the two roles separate.

```sh
moon test chassis_power_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestChassis(DirectDistributionAndSupplyingOutlets|PowerLinksDoNotFallBack)$' .
python3 tools/test_packaged_inventory.py
```

## Chassis direct fan and power supply links

[DMTF Chassis v1.27.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_27_0.json)
defines optional modern `Links.Fans` and `Links.PowerSupplies` independently
of subsystem inventories. MoonRedfish follows only the chosen array,
as do the pinned [fan getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L886-L890)
and [power supply getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L914-L918).
A middle fan 404 retains its full URI while available fan order and
zero/null readings remain intact. A same-ID PSU is a distinct resource.
Absent declarations never cause a probe of a parent, subsystem, or
deprecated inventory, and the example displays links without refetching.

```sh
moon test chassis_fan_supply_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestChassis(DirectModernFanAndPowerSupplyLinks|FanAndSupplyLinksDoNotProbeSubsystems)$' .
python3 tools/test_packaged_inventory.py
```

## Cooling loop connectivity and placement

[DMTF Chassis v1.27.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_27_0.json)
and [DMTF CoolingLoop v1.1.0](https://redfish.dmtf.org/schemas/v1/CoolingLoop.v1_1_0.json)
distinguish connecting a chassis from the loop's own physical chassis
and facility. MoonRedfish and the pinned
[chassis getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L834-L838)
and [loop getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingloop.go#L175-L190)
read only the requested scope. The fixture has two different chassis,
independent facility placement, a middle loop 404 by URI, and an observed
zero. Null and absent containers yield no inferred request. No connector
or transitive links are traversed by these getters; the example prints
declared addresses.

```sh
moon test cooling_loop_placement_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestCoolingLoop(ConnectivityAndPhysicalPlacement|PlacementDoesNotFallback)$' .
python3 tools/test_packaged_inventory.py
```

## Cooling equipment facility and managers

[DMTF CoolingUnit v1.5.0](https://redfish.dmtf.org/schemas/v1/CoolingUnit.v1_5_0.json)
and [DMTF CoolingLoop v1.1.0](https://redfish.dmtf.org/schemas/v1/CoolingLoop.v1_1_0.json)
define physical placement separately from managing equipment.
MoonRedfish and pinned GoFish keep the
[unit facility and manager links](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingunit.go#L309-L321)
separate from the [loop's managers](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/coolingloop.go#L191-L195).
Declaration order and a middle manager 404 remain visible. Missing or
null links do not borrow from a facility, follow a chassis, or fetch an
alternative `CoolingManagerURI`; manager diagnostic data is also out of scope.
The example prints each declaration on the describing resource.

```sh
moon test cooling_equipment_organization_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestCoolingEquipment(DeclaredFacilityAndManagers|OrganizationDoesNotInfer)$' .
python3 tools/test_packaged_inventory.py
```

## Storage enclosures and hosting systems

[DMTF Storage v1.21.0](https://redfish.dmtf.org/schemas/v1/Storage.v1_21_0.json)
separates attached enclosure chassis from hosting storage systems.
MoonRedfish and the [pinned GoFish getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storage.go#L684-L693)
read only the requested declared targets. A failed enclosure URI
remains visible and available enclosure order is retained. A host and
enclosure with the same short ID remain distinct. The snapshot reports
each declaration without opening it. No topology is inferred from a
URI or NVMe discovery, and no descendant storage or drive is accessed.

```sh
moon test storage_placement_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorage(DeclaredEnclosuresAndHosts|PlacementDoesNotFallBackOrDiscover)$' .
python3 tools/test_packaged_inventory.py
```

## Declared storage system catalog and roles

[DMTF ServiceRoot v1.19.0](https://redfish.dmtf.org/schemas/v1/ServiceRoot.v1_19_0.json)
defines an advertised `StorageSystems` collection for storage servers.
MoonRedfish and the pinned
[GoFish getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L531-L538)
read that collection and preserve order through continuation and a middle
member 404. `HostingRoles` is read as reported, including an unknown role.
The DMTF collection expects a `StorageServer` role; this read view exposes
missing/null/empty rather than inventing it or removing that member.
No generic Systems, Swordfish services, or subordinate Storage is read.

```sh
moon test storage_system_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(DeclaredStorageSystemCatalogAndRoles|StorageSystemsCatalogDoesNotFallback)$' .
python3 tools/test_packaged_inventory.py
```

## Drive enclosure and storage declarations

[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)
defines separate chassis and storage links. MoonRedfish and the pinned
[GoFish chassis](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L730-L737)
and [storage getters](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L758-L765)
read only the target of the selected declaration. The fixture verifies
that a different drive URI prefix and same-ID chassis and subsystem
do not affect placement. An explicit 404 is not treated as absence.
The readers do not follow volumes, drive lists or reverse declarations;
the example displays the two observed URIs without extra requests.

```sh
moon test drive_placement_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDrive(DeclaredEnclosureAndStorageSubsystem|PlacementDoesNotInferAndKeepsDeclaredFailure)$' .
python3 tools/test_packaged_inventory.py
```

## Drive pool membership and pool dedicated spares

[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)
declares pool membership; [Swordfish StoragePool v1.9.2](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_2.json)
separately declares dedicated spare drives. MoonRedfish and pinned GoFish
read the [drive pool](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L766-L770)
or [pool spare](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L425-L429)
declarations only. Spare order, a middle 404 and byte versus block size
are preserved. A spare does not acquire a reverse membership link and
no allocated volume is used to synthesize a pool spare. The snapshot
labels pool and RAID volume spares distinctly. There are no pool or
drive assignment operations.

```sh
moon test drive_pool_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDrive(PoolMembershipAndPoolDedicatedSpares|AndPoolLinksDoNotFallbackToVolumes)$' .
python3 tools/test_packaged_inventory.py
```

## Storage pool owners and direct allocations

[Swordfish StoragePool v1.9.2](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_2.json)
defines a separate owning Storage link and directly allocated pools.
MoonRedfish and the [pinned GoFish readers](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L430-L450)
preserve direct child order across continuation and a middle 404 by full URI.
The 64-bit fixture preserves the JSON number text for the exact allocated
count of `9007199254740993` bytes.
A child does not acquire the parent's Storage owner. No descendant pool,
allocated volume, or owner inventory is visited; missing and null do not
cause a guessed read. The offline example displays one direct child summary.

```sh
moon test storage_pool_topology_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStoragePool(DirectAllocationAndOwningStorage|TopologyDoesNotGuessFromNearbyLinks)$' .
python3 tools/test_packaged_inventory.py
```

## Storage pool spare resource set summaries

[Swordfish StoragePool v1.9.2](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_2.json)
and the [SNIA Swordfish 1.2.6 Property Guide](https://www.snia.org/sites/default/files/technical-work/swordfish/release/v1.2.6/pdf/Swordfish_v1.2.6_PropertyGuide.pdf)
describe separate spare-set links and independent availability and timing
fields. MoonRedfish and the [pinned pool getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L438-L442)
preserve readable order and a 404 by full URI. The fixture keeps `PT0S`
and `PT2H` unchanged. MoonRedfish distinguishes false, missing and null;
the [GoFish boolean](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/spareresourceset.go#L24-L36)
collapses null and missing to false. No location detail is displayed and
the summary reads do not navigate to individual spares or replacement sets.

```sh
moon test spare_resource_set_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStoragePool(DeclaredSpareResourceSets|SpareSetLinksDoNotFallback)$' .
python3 tools/test_packaged_inventory.py
```

## Drive PCIe and network function declarations

[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)
defines separate `Links.PCIeFunctions` and `Links.NetworkDeviceFunctions`.
MoonRedfish and the [pinned GoFish readers](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L743-L752)
retain exact role URI, available PCIe function ordering and a middle 404.
Different function roles with the same short ID remain separate.
The fixture preserves class code and explicit false availability,
and does not open endpoints, unrelated function links, metrics or
configuration. The snapshot prints only the declared addresses.

```sh
moon test drive_function_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDrive(DeclaredPCIeAndNetworkFunctions|FunctionLinksDoNotFallbackToEndpoints)$' .
python3 tools/test_packaged_inventory.py
```

## Drive active and applicable firmware metadata

[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)
defines independent active and applicable SoftwareInventory declarations.
MoonRedfish and the pinned [active getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L722-L729)
and [applicable getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L753-L757)
read only the selected metadata. The fixture retains version spelling,
applicable order, and a middle 404. A newer-looking version is not treated
as active. No image file or related item is fetched, and no update or
activation is attempted. The example separates the actual active metadata
read from the declared applicable addresses.

```sh
moon test drive_software_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDrive(DeclaredActiveAndApplicableSoftwareImages|ActiveFirmwareIsNotInferredFromAvailableImages)$' .
python3 tools/test_packaged_inventory.py
```

## Manager active and applicable firmware metadata

[DMTF Manager v1.24.0](https://redfish.dmtf.org/schemas/v1/Manager.v1_24_0.json)
defines separate active and applicable firmware metadata links.
MoonRedfish and the pinned [active](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manager.go#L773-L780)
and [applicable GoFish readers](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manager.go#L827-L831)
retain the independent manager version string, active reported version,
declared order, and the full URI of a middle 404. Neither the version
string nor the available list fills a missing active link. The metadata
read does not open diagnostics, related items, or firmware payloads,
and no activation or update is performed.

```sh
moon test manager_software_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestManager(DeclaredActiveAndApplicableSoftwareImages|FirmwareDoesNotInferActiveImage)$' .
python3 tools/test_packaged_inventory.py
```

## Declared Redfish service provider

[DMTF ServiceRoot v1.19.0](https://redfish.dmtf.org/schemas/v1/ServiceRoot.v1_19_0.json)
defines `Links.ManagerProvidingService` as a separate singleton.
MoonRedfish and the [pinned GoFish getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L348-L355)
read that exact manager, not the first member of the Managers catalog.
An explicitly declared 404 remains an error, while missing and null
require no requests. The read does not open sessions, diagnostics or
another manager; the snapshot displays only the provider declaration.

```sh
moon test service_providing_manager_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ServiceRootDeclaredProvidingManager|ServiceProviderIsNotInferredAndKeeps404)$' .
python3 tools/test_packaged_inventory.py
```

## Manager managed and managing peers

[DMTF Manager v1.24.0](https://redfish.dmtf.org/schemas/v1/Manager.v1_24_0.json)
defines independent `ManagerForManagers` and `ManagedBy` link arrays.
MoonRedfish and the [pinned GoFish readers](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manager.go#L781-L800)
retain available order and a middle 404 by full URI. The fixture has a
back reference and an omitted reverse declaration; neither changes the
requested traversal or implies a reciprocal link. No system, diagnosis,
session or manager action is accessed. The snapshot prints the two roles
separately from the manager collection.

```sh
moon test manager_peer_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestManager(SeparateManagedAndManagingPeers|PeersDoNotFallbackToOtherRoles)$' .
python3 tools/test_packaged_inventory.py
```

## Declared typed manager catalog

[DMTF ServiceRoot v1.19.0](https://redfish.dmtf.org/schemas/v1/ServiceRoot.v1_19_0.json)
defines a Managers catalog independent of the providing manager link.
The [pinned GoFish getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L460-L467)
and MoonRedfish's additive typed entry point retain readable order
across continuation and a 404 by full URI. A vendor manager type is
reported unchanged; MoonRedfish distinguishes null firmware and absent
status. The snapshot exercises the typed entry point directly. The
collection read does not fetch a provider, diagnostics or manager peers.

```sh
moon test manager_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(DeclaredManagerCatalogWithPartialMembers|ManagerCatalogDoesNotUseProvidingManager)$' .
python3 tools/test_packaged_inventory.py
```

## Storage pool class of service catalog

[Swordfish StoragePool v1.9.2](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_2.json)
declares its supported classes; the [SNIA Swordfish specification, ClassOfService 1.2.0](https://www.snia.org/sites/default/files/technical-work/swordfish/release/v1.2.8/pdf/Swordfish_v1.2.8_Specification.pdf)
describes their own version field. MoonRedfish and the
[pinned GoFish pool getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L459-L466)
preserve readable order across continuation and the full URI of a
middle 404. The summary keeps `01.02.003` without normalization.
An explicitly supplied catalog and a direct metadata read pair with
[GoFish class reads](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/classofservice.go#L118-L127).
No security, protection or other policy line is read, and a missing
catalog does not select a default. The snapshot displays the version only.

```sh
moon test class_of_service_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStoragePool(DeclaredClassOfServiceCatalog|ClassesDoNotFallBack)$' .
python3 tools/test_packaged_inventory.py
```

## Storage service default and class catalog

[Swordfish StorageService v1.7.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageService.v1_7_0.json)
defines an advertised catalog and a separate modern default declaration.
MoonRedfish and the pinned [catalog getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L303-L310)
and [default getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L350-L354)
preserve readable catalog order, a full-URI 404, and expanded-first
default reads. The reported default need not be the first entry, and
an absent or null default does not use the deprecated nested property.
The summary does not read policy lines or modify any selection.

```sh
moon test storage_service_class_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageService(SeparateDefaultAndClassCatalog|DefaultDoesNotChooseFromCatalogOrDeprecatedLink)$' .
python3 tools/test_packaged_inventory.py
```

## Storage service spare resource sets

[Swordfish StorageService v1.7.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageService.v1_7_0.json)
defines a top-level spare-set array separate from the pool declarations.
MoonRedfish and the [pinned GoFish reader](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L415-L419)
use that array's ordered readable members and retain the full URI of a
middle 404. The reported duration `PT00H02M` is not normalized. An
explicitly supplied collection pairs with the
[GoFish collection reader](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/spareresourceset.go#L92-L96).
Neither path opens pools, physical spares, or replacement sets. The
snapshot labels service spare summaries separately from pool summaries.

```sh
moon test storage_service_spare_sets_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageService(TopLevelSpareSets|SpareSetsDoNotFallBack)$' .
python3 tools/test_packaged_inventory.py
```

## Declared file system metadata

[Swordfish StorageService v1.7.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageService.v1_7_0.json)
and [FileSystem v1.4.2](https://redfish.dmtf.org/schemas/swordfish/v1/FileSystem.v1_4_2.json)
describe an advertised metadata collection and separate block size and
capacity fields. MoonRedfish and the [pinned GoFish getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L379-L386)
keep readable order through continuation and the full URI of a middle
404. The 64-bit fixture preserves `9007199254740993` allocated bytes
from the original JSON number text. The model does not infer capacity
from `RemainingCapacity` or visit shares and metrics; the example
prints the metadata without mounting or accessing any filesystem.

```sh
moon test file_system_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageService(DeclaredFileSystemInventory|FileSystemsDoNotUseNestedAlias)$' .
python3 tools/test_packaged_inventory.py
```

## Declared file system savings and I/O

[Swordfish FileSystemMetrics v1.1.0](https://redfish.dmtf.org/schemas/swordfish/v1/FileSystemMetrics.v1_1_0.json)
defines separately reported byte savings and I/O observations.
MoonRedfish and the [pinned GoFish getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/filesystem.go#L297-L301)
use already expanded metadata once, then follow only its declared link.
The 64-bit fixture retains the exact decimal value
`9007199254740993` alongside zero, null, `33` KiB and `PT0.003S`.
No fallback uses legacy inline FileSystem statistics; no share,
file contents, or operation is accessed.

```sh
moon test file_system_metrics_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFileSystem(DeclaredMetricsAndExactSavings|MetricsDoNotUseEmbeddedLegacyIOStatistics)$' .
python3 tools/test_packaged_inventory.py
```

## Reported file system remaining capacity

The [SNIA Swordfish 1.2.6 Property Guide](https://www.snia.org/sites/default/files/technical-work/swordfish/release/v1.2.6/pdf/Swordfish_v1.2.6_PropertyGuide.pdf)
and [pinned GoFish file-system fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/filesystem.go#L164-L180)
describe reported remaining capacity and percentage. The 64-bit fixture
keeps `18014398509481986` allocated bytes separate from
`9007199254740993` reported remaining bytes and retains a reported
zero. MoonRedfish preserves missing and null separately; it does not
compute values from other fields or fetch metrics. The snapshot labels
remaining data and the percentage separately from allocated capacity.

```sh
moon test file_system_remaining_capacity_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFileSystem(ReportedRemainingCapacityIsIndependent|MissingOrNullRemainingCapacityIsUncomputed)$' .
python3 tools/test_packaged_inventory.py
```

## File system geometry and naming metadata

[Swordfish FileSystem v1.4.2](https://redfish.dmtf.org/schemas/swordfish/v1/FileSystem.v1_4_2.json)
and [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/filesystem.go#L92-L142)
describe block geometry, allocation units and filename behavior.
The fixture retains a 4,096-byte block, 65,536-byte cluster and a
255-byte name limit independently, with `CasePreserved=true` and
`CaseSensitive=false`. MoonRedfish keeps missing/null/false distinct;
the GoFish booleans collapse them to false. It does not probe a share,
file or mounted filesystem. The snapshot displays the reported values.

```sh
moon test file_system_geometry_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFileSystem(SeparateAllocationAndNamingMetadata|GeometryDoesNotDeriveValues)$' .
python3 tools/test_packaged_inventory.py
```

## Reported file system access and encodings

[Swordfish FileSystem v1.4.2](https://redfish.dmtf.org/schemas/swordfish/v1/FileSystem.v1_4_2.json)
and [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/filesystem.go#L80-L105)
describe the access and character-set lists. The fixture retains order,
duplicates and unfamiliar names without consulting the advertised share.
MoonRedfish keeps a null array entry distinct from a reported empty string;
pinned GoFish's string slices read both as empty strings. The offline
snapshot displays the reported capabilities and encodings, not permissions.

```sh
moon test file_system_capabilities_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFileSystem(ReportsAccessAndEncodings|AccessAndEncodingsPresence)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage pool remaining percentage

[Swordfish StoragePool v1.9.0](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_0.json)
and [pinned GoFish](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L204-L209)
describe the pool's separate, integer `RemainingCapacityPercent`.
The synthetic read keeps the reported zero and does not compute a fallback
from available byte counters. MoonRedfish distinguishes missing from null;
the GoFish pointer reads both as nil. The SDK only reads the requested pool,
not its metric, backing-source or allocation links. The snapshot shows the
reported percentage under the declaring service and system subsystem pools.

```sh
moon test storage_pool_remaining_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStoragePool(UsesReportedRemainingPercent|DoesNotDeriveRemainingPercent)$' .
python3 tools/test_packaged_inventory.py
```

## File system inline capacity sources

[Swordfish FileSystem v1.4.2](https://redfish.dmtf.org/schemas/swordfish/v1/FileSystem.v1_4_2.json),
[Capacity v1.2.2](https://redfish.dmtf.org/schemas/swordfish/v1/Capacity.v1_2_2.json)
and [pinned GoFish](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/capacity.go#L46-L68)
describe each source row's provided capacity. Both versions read the
supplied rows in order and retain `9007199254740993` bytes on supported
64-bit hosts. The snapshot shows two supplied rows beside a reported
count of three; neither is used to synthesize a missing row, allocate
capacity, or inspect linked providers. MoonRedfish preserves missing, null
and zero counts separately; pinned GoFish's plain `int` reads all as zero.

```sh
moon test file_system_capacity_sources_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFileSystem(ReportsInlineCapacitySources|CapacitySourcesDoNotSupplyCount)$' .
python3 tools/test_packaged_inventory.py
```

## Storage pool inline capacity sources

[Swordfish StoragePool v1.9.0](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_0.json),
[Capacity v1.2.2](https://redfish.dmtf.org/schemas/swordfish/v1/Capacity.v1_2_2.json)
and [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L64-L68)
describe the pool's supplied capacity-source rows and optional total.
The fixture keeps exact reported capacities separated between one
service and one subsystem pool that share local ID `B`. Both readers
keep count and row length independent. MoonRedfish retains omitted,
null and zero count states separately, where GoFish's plain integer
collapses them. Neither reader visits the advertised provider links.

```sh
moon test storage_pool_capacity_sources_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStoragePool(ReportsOwnInlineCapacitySources|CapacitySourceCountIsIndependent)$' .
python3 tools/test_packaged_inventory.py
```

## Volume inline capacity sources

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json),
[Capacity v1.2.2](https://redfish.dmtf.org/schemas/swordfish/v1/Capacity.v1_2_2.json)
and [pinned GoFish Volume fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L402-L408)
describe inline capacity allocation observations under one logical volume.
The same fixture keeps capacity-source bytes exact and separate from volume
capacity; its reported count may differ from its supplied rows. Both
typed readers leave provider links alone; MoonRedfish distinguishes
missing, null and zero counts where GoFish uses an integer zero.

```sh
moon test volume_capacity_sources_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsInlineCapacitySources|DoesNotInferCapacitySourcesCount)$' .
python3 tools/test_packaged_inventory.py
```

## File system declared class of service

[Swordfish FileSystem v1.4.2](https://redfish.dmtf.org/schemas/swordfish/v1/FileSystem.v1_4_2.json)
and the [pinned GoFish getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/filesystem.go#L207-L231)
use the file system's own `Links.ClassOfService`. Both readers fetch
just that object when asked; they do not choose a service or pool
default, use a lookalike top-level key, or read linked policy details.
The selected class retains a leading-zero version string, and a
missing linked resource reports its 404 instead of falling back.
MoonRedfish preserves missing and null link declarations separately;
the Go getter returns nil for either.

```sh
moon test file_system_class_of_service_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFileSystem(ReadsOwnDeclaredClass|DoesNotInferClassOfService|RetainsClassReadFailure)$' .
python3 tools/test_packaged_inventory.py
```

## Reported file system replica targets

[Swordfish FileSystem v1.4.2](https://redfish.dmtf.org/schemas/swordfish/v1/FileSystem.v1_4_2.json)
and [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/filesystem.go#L183-L195)
expose the replication flag, target references and reported count.
Both readers preserve the ordered local and remote URI text without
requesting any target. The flag is not derived from the target list,
the count is not computed, and an old `Links.ReplicaCollection` does
not provide a fallback. MoonRedfish preserves missing and explicit null
separately from a reported false or zero; GoFish's scalars do not.

```sh
moon test file_system_replication_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestFileSystem(ReportsReplicaTargetsWithoutReading|DoesNotDeriveReplicationMetadata)$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume replica targets

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and [pinned GoFish Volume fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L549-L572)
separately describe replica object references, remote URI strings,
the count and flag. Both readers retain the source order and do not
visit advertised targets. The flag and count are read, never inferred;
MoonRedfish keeps missing and null separate from false or zero.
MoonRedfish also distinguishes a remote-list null entry from an empty
string; GoFish reads both as an empty string.

```sh
moon test volume_replication_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(SeparatesReplicaTargetDeclarations|ReplicationFieldsRemainIndependent)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage pool replication and replacement count

[Swordfish StoragePool v1.9.0](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_0.json)
and [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagepool.go#L199-L215)
describe these separate values on a pool. The fixture retains a reported
replacement count of zero while the pool has one listed source and an
enabled replication flag. The typed read does not visit allocations,
derive a volume's status, or launch recovery. MoonRedfish distinguishes
missing and null; the GoFish pointer collapses them, and its flag also
collapses both into false.

```sh
moon test storage_pool_replication_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStoragePool(ReportsReplicationAndReplacementCount|DoesNotDeriveReplacementReadiness)$' .
python3 tools/test_packaged_inventory.py
```

## Volume declared providing storage pool

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and [pinned GoFish](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1052-L1058)
use the explicit `Links.ProvidingStoragePool` singleton. A selected
summary is read only on an explicit call, carries exact reported
capacity bytes, and retains a target 404. Both clients avoid source
arrays, reverse allocation, and similarly named top-level keys.
MoonRedfish distinguishes missing and null; GoFish returns nil for
both. The offline snapshot displays the different service and
system declarations without adding a provider read.

```sh
moon test volume_providing_pool_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReadDeclaredProvidingPool|ProvidingPoolDoesNotFallBack)$' .
python3 tools/test_packaged_inventory.py
```

## Volume declared class of service

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and [pinned GoFish](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L995-L1001)
follow the volume's explicit `Links.ClassOfService` declaration on
request. Both readers retain the reported version and target 404;
they do not visit similarly named top-level fields, other defaults,
provider pools or detailed lines of service. MoonRedfish distinguishes
missing and null, where the Go getter returns nil for both.

```sh
moon test volume_class_of_service_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReadsOnlyDeclaredClass|DoesNotInferMissingClass)$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume cache policies and state

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and the [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L532-L603)
represent distinct report fields. The example shows a protected write-back
policy and degraded write-cache state together, with journaling reported
independently. It does not infer controller or journal state or take
action. MoonRedfish preserves null and absence apart from an empty
string; these GoFish string-based enum fields collapse them.

```sh
moon test volume_cache_observations_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsCachePoliciesAndState|DoesNotDefaultCacheObservations)$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume operation observations

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and [pinned GoFish operation fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1241-L1257)
expose operations already reported on a volume. Both readers preserve order,
reported zero and the raw progress integer rather than inferring or
clamping it. Legacy names never provide a modern type. MoonRedfish
separates missing from null, and neither reader visits the declared
associated registry or starts, polls, or cancels work.

```sh
moon test volume_operation_observations_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsOperationObservations|DoesNotDeriveOperationFields)$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume block and strip geometry

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and [pinned GoFish Volume fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L389-L580)
report separate geometry fields. One striped test distinguishes 4,096-byte
blocks, a maximum of 16,384 bytes, a 65,536-byte single-member strip
and 262,144-byte optimum I/O. The RAID1 snapshot keeps a strip unreported.
MoonRedfish distinguishes missing and null for the new exact byte fields,
which the GoFish pointer fields both decode as nil. Neither reader derives
geometry, changes layouts, or asks member drives to supply missing fields.

```sh
moon test volume_geometry_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsSeparateBlockAndStripSizes|DoesNotInferGeometryFields)$' .
python3 tools/test_packaged_inventory.py
```

## Offline exact volume capacity

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and [pinned GoFish](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L397-L400)
report a nullable integer byte count. A typed Go `*int` on the
tested 64-bit host and the new raw-resource accessor retain distinct
2^53, 2^53+1 and Int64 maximum values. MoonRedfish separates missing
from null and rejects negative amounts as before, whereas GoFish
accepts a negative signed integer. The external packaged consumer
also checks rejection of large caller-created rounded JSON without
original digits. The older `Volume.capacity_bytes` and typed lists
keep their existing Double-based acceptance limits.

```sh
moon test examples/inventory_snapshot/volume_capacity_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeCapacityBytesExact$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume NVMe namespace metadata

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and the [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1127-L1202)
report namespace identity and selected properties within the volume.
Both readers keep the ID's exact spelling and never merge different
owners sharing that text. The two type fields remain independent.
MoonRedfish retains missing, null and false separately; GoFish's
plain boolean does not. Namespace reads do not open devices,
controllers, attachment lists, or data.

```sh
moon test volume_nvme_namespace_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsScopedNVMeNamespaceMetadata|DoesNotInferNVMeNamespaceType)$' .
python3 tools/test_packaged_inventory.py
```

## Reported active NVMe LBA format

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and the [pinned GoFish structures](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1102-L1151)
distinguish an instance's active format from namespace capabilities.
Both readers retain the reported 4,096 data bytes and zero metadata
bytes without considering a capability entry or older format hint.
MoonRedfish distinguishes null, absence and reported zero; GoFish
collapses null and absence. No media is opened or formatted.

```sh
moon test volume_nvme_lba_format_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReadsOnlyCurrentNVMeLBAFormat|DoesNotInferActiveNVMeLBAFormat)$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume capacity breakdown

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and the [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L394-L405)
report allocated-capacity categories separately from raw size;
the [percentage field](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L543-L548)
is also a separate observation. The fixture retains exact raw category
bytes (including beyond 2^53) and a reported remaining percent rather
than deriving either from the other. MoonRedfish distinguishes missing
and null where GoFish reports zero-valued objects or nil pointers.
Neither client visits sources or metrics to fill missing data.

```sh
moon test volume_capacity_breakdown_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsCapacityBreakdownAndPercent|DoesNotDeriveRemainingCapacity)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage low-space thresholds

The Swordfish [FileSystem](https://redfish.dmtf.org/schemas/swordfish/v1/FileSystem.v1_4_2.json),
[StoragePool](https://redfish.dmtf.org/schemas/swordfish/v1/StoragePool.v1_9_0.json)
and [Volume](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
schemas describe per-resource threshold arrays with nullable integer
entries. [Pinned GoFish](https://github.com/stmcginnis/gofish/tree/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas)
represents each as a slice of integer pointers. Both readers preserve
order, repetition, zero and null entries. MoonRedfish also distinguishes
a missing array from explicit null, where the Go slice collapses both.
The fixture does not evaluate remaining space or generate an event.

```sh
moon test storage_low_space_thresholds_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorage(ThresholdsAreReportedPerResource|ThresholdArrayPresence)$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume encryption metadata

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and the [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L430-L434)
describe separate state and encryption type observations. Both readers
keep source order and unrecognized strings, without opening a key
service or reading content. MoonRedfish independently preserves false,
missing and explicit null; GoFish's plain boolean maps them to false.
No encryption action is exposed by these reads.

```sh
moon test volume_encryption_metadata_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsEncryptionMetadataOnly|DoesNotInferEncryptedState)$' .
python3 tools/test_packaged_inventory.py
```

## Reported drive encryption metadata

[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)
and [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L235-L240)
keep capability and status separate. Both readers preserve the
legacy spelling `Unecrypted` and unknown values without treating
these as assertions of effective protection or contacting related
resources. MoonRedfish differentiates missing and null from
reported empty text; GoFish's string types collapse them.

```sh
moon test drive_encryption_metadata_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDrive(ReportsSeparateEncryptionAbilityAndStatus|DoesNotInferEncryptionStatus)$' .
python3 tools/test_packaged_inventory.py
```

## Reported drive spare type and indicator

[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)
and [pinned GoFish Drive](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L265-L404)
declare independent hot-spare and status-indicator fields. The fixture
preserves their original text, including new values, without adding
a volume's missing dedicated-spare relationship. The snapshot pairs
the existing RAID association with separate drive observations.
MoonRedfish distinguishes missing and null from reported empty text;
the GoFish string-based types collapse them.

```sh
moon test drive_spare_observations_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDrive(SpareObservationsDoNotSupplyVolumeMembership|DoesNotInferStatusIndicator)$' .
python3 tools/test_packaged_inventory.py
```

## Reported drive operation observations

[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)
and [pinned GoFish Drive operations](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/drive.go#L815-L838)
describe reported progress on an existing drive. Both readers preserve
its order, unsigned integer progress and separate names, without
following the associated task. The schema describes 0 to 100; both
readers retain a reported 101 rather than claiming to validate the
range. MoonRedfish preserves null and absence separately and never
treats a legacy name as a modern type.

```sh
moon test drive_operation_observations_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDrive(ReportsOperationObservationsWithoutTasks|OperationProgressIsUnsignedAndSeparate)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage controller protocols and RAID capabilities

[DMTF StorageController v1.11.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_11_0.json)
and [pinned GoFish fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagecontroller.go#L146-L154)
distinguish the two protocol lists and the supported RAID list.
Both readers keep the reported order and unfamiliar labels.
MoonRedfish preserves a nullable RAID entry separately from an empty
string, where GoFish's RAID enum slice represents both as empty
strings. Neither reader opens drives, volumes or a legacy resource
to derive capabilities.

```sh
moon test storage_controller_capabilities_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageController(ReportsIndependentCapabilities|CapabilitiesAreNotInferred)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage controller cache summary

[DMTF StorageController v1.11.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_11_0.json)
and the [pinned GoFish cache type](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storage.go#L798-L814)
provide total and persistent mebibytes and separate status. The
example retains zero persistent MiB with nonzero total, and the
synthetic check keeps different controller and cache health values.
MoonRedfish preserves separate missing and null states; GoFish's
unsigned pointers and status object do not. No device or volume is
read to supply these values.

```sh
moon test storage_controller_cache_summary_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageController(ReportsCacheSizesAndHealth|CacheSummaryDoesNotDeriveFields)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage controller resource rates

[DMTF StorageController v1.11.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_11_0.json)
and the [pinned GoFish rates type](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storage.go#L954-L971)
describe independent reported resource percentages. The fixture keeps
zero for consistency checking and 35 for rebuilding. Neither reader
opens a volume or task to infer a rate, and no scheduling occurs.
MoonRedfish keeps missing and null separate while GoFish's pointer
values collapse them; a reported zero is retained in both.

```sh
moon test storage_controller_rates_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageController(ReportsIndependentResourceRates|DoesNotInferResourceRates)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage controller NVMe queues

[DMTF StorageController v1.11.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_11_0.json)
and [pinned GoFish NVMe controller fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagecontroller.go#L594-L637)
describe these separate inline observations. The sample keeps a
zero-based maximum queue-size index of 63, not a computed entry count.
Both readers preserve zero for an allocated count and do not visit
an attachment or discovery endpoint. MoonRedfish distinguishes
missing from null; the GoFish pointers collapse them.

```sh
moon test storage_controller_nvme_queues_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageController(ReportsNVMeQueuesWithoutConvertingIndex|DoesNotInferNVMeQueueProperties)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage controller NVMe placement capabilities

[DMTF StorageController v1.11.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_11_0.json)
and [pinned GoFish controller fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagecontroller.go#L553-L628)
separate a maximum attachment count from capability flags. The
fixture keeps zero and false without inferring either from another
field or opening namespace and group resources. MoonRedfish
preserves missing, null and false separately; GoFish's boolean
defaults collapse them.

```sh
moon test storage_controller_nvme_placement_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageController(ReportsNVMePlacementCapabilities|NVMePlacementDoesNotInferTopology)$' .
python3 tools/test_packaged_inventory.py
```

## Reported storage controller NVMe ANA observations

[DMTF StorageController v1.11.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_11_0.json)
and the [pinned GoFish ANA type](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storagecontroller.go#L466-L492)
describe ordered Asymmetric Namespace Access report entries. Neither
observation reads a target. MoonRedfish retains an inline volume
URI as data and distinguishes an explicit null entry from an empty
object; a GoFish null entry is a zero-valued ANA struct. The GoFish
separate `Volume(client)` navigation is not matched by this API
or exercised as part of the observation. No path availability is inferred.

```sh
moon test storage_controller_nvme_ana_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageController(ReportsNVMeANAWithoutReadingVolumes|NVMeANADoesNotInferRows)$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume ANA group ID

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
describes a nullable number, and [pinned GoFish](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1093-L1099)
uses `*float64` for this field. The paired fixtures keep reported
zero and the fractional numeric observation without casting to an
integer. MoonRedfish preserves missing and null independently, where
GoFish returns a nil pointer. The number does not supply a controller
ANA state or a globally identifiable group.

```sh
moon test volume_ana_group_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReadsOwnANAGroupNumber|DoesNotInferANAGroupNumber)$' .
python3 tools/test_packaged_inventory.py
```

## Reported volume NVMe namespace feature flags

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and [pinned GoFish namespace features](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1205-L1239)
give separate flags. The packaged sample shows a namespace that
reports thin-provisioning support alongside a volume that reports it
is not configured. MoonRedfish keeps missing, null and false apart,
where GoFish's booleans do not. No supporting device or data is read.

```sh
moon test volume_nvme_features_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsNVMeNamespaceFeatures|DoesNotInferNVMeNamespaceFeatures)$' .
python3 tools/test_packaged_inventory.py
```

## Reported NVMe LBA format options

[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json)
and [pinned GoFish namespace fields](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1127-L1188)
separate the formatted-size code, format list and count. The example
keeps a reported count of four and only three list entries alongside
the current reported data bytes. The schema describes the count as
the number of combinations, despite its `By` annotation; the
snapshot shows that raw scalar without a unit or conversion.
MoonRedfish preserves null list entries separately from empty text,
where the GoFish string-based enum represents both as empty.
Neither reader chooses, derives, or applies a format.

```sh
moon test volume_nvme_format_report_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolume(ReportsNVMeFormatOptionsSeparately|NVMeFormatOptionsAreNotInferred)$' .
python3 tools/test_packaged_inventory.py
```

## Declared root storage and volume inventory

[DMTF ServiceRoot v1.20.0](https://redfish.dmtf.org/schemas/v1/ServiceRoot.v1_20_0.json)
separates `Storage`, `StorageServices` and `StorageSystems`. The
[SNIA Swordfish mockup catalogue](https://swordfishmockups.com/) describes
direct root storage discovery, and [pinned GoFish Service.Storage](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L515-L521)
reads the advertised collection. Paired in-memory fixtures preserve
both pages, one unreadable storage member, and a separate volume
read on the selected subsystem. Neither reader guesses the directory
or uses a sibling declaration as a fallback. The packaged snapshot
prints the same flow in its larger synthetic archive, not on a device.

```sh
moon test root_storage_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestServiceRoot(StorageRetainsSubSystemsAndDeclaredVolumes|StorageDoesNotFallBack)$' .
python3 tools/test_packaged_inventory.py
```

## Storage subsystem controller discovery

The synthetic inventory snapshot and the pinned GoFish v0.27.0 test read a shelf
with a declared `Controllers` collection and no volumes. Its middle member returns
404. Both retain controller IDs B and A in that order with their original firmware strings.
The failure is attributed to the unavailable member URI.

```sh
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageControllersWithoutVolumes$' .
moon test storage_controllers_test.mbt --frozen --target native --deny-warn
python3 tools/test_packaged_inventory.py
```

## Embedded storage controller inventory

A synthetic Storage v1.12 response contains two `StorageControllers` entries and
omits `Controllers` and `Volumes`. MoonRedfish and GoFish v0.27.0 read models
Shelf B, Shelf A and firmware strings `02.01`, `01.08` in order. Both issue only
the owner GET. GoFish declares the slice as `[]StorageController`; its element
type exposes model and firmware. A separate decode using GoFish's legacy
`StorageStorageController` type confirms member IDs `007` and `02`.
The MoonBit test also checks absent, null and empty values and a resource that
declares both forms.

```sh
moon test storage_embedded_controllers_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestEmbeddedStorageControllers$' .
```

## Reported Storage array counts

The [synthetic Storage record](../../tools/fixtures/controller-inventory.json)
reports seven drives, zero redundancy entries and five embedded controllers.
Its saved arrays contain one drive link and one embedded controller. A separate
modern controller collection contains two members. The demo reads only the
owner record. The tests cover exact signed 64-bit integer tokens above 2^53,
independent annotations and absent values. GoFish v0.27.0 uses Go integers and
decodes missing or null counts to zero. MoonRedfish preserves their presence.
[DMTF Storage v1.21.0](https://redfish.dmtf.org/schemas/v1/Storage.v1_21_0.json)

```sh
moon test storage_embedded_controllers_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSavedStorageArrayCounts$' .
```

## Chassis drive discovery

The saved [chassis-only archive](../../tools/fixtures/chassis-drives.json) declares
a two-page drive collection and a separate legacy member. GoFish v0.27.0 and
MoonRedfish retain drives B and A in that order and report one 404 at the missing
member URI. An empty or unreadable declared collection never triggers a legacy
read. A missing, null, empty or ID-only modern link allows the legacy member
list to be read. With neither address source, the result is an explicit empty
list and there are no member GETs. An advertised empty collection instead
returns nil items (`Null` in MoonRedfish).

`ChassisInfo::linked_drives_count()` reads only `Links.Drives@odata.count`.
The bundled chassis parts demo reports 7 with one legacy link and no captured
drive records for the sled. The SDK test also retains 9007199254740993 exactly.
GoFish v0.27.0 exposes one integer: when the top-level annotation decodes to
zero it uses a positive nested count, and missing or null decodes to zero.
MoonRedfish preserves the nested annotation's own presence and value even
when a different top-level count is present.

```sh
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSavedChassisDriveCount$' .
```

```sh
moon test chassis_drives_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestChassisDriveDiscovery$' .
```

## Storage group volume mappings

The [saved archive](../../tools/fixtures/storage-group-mappings.json) declares
storage groups, pools and volumes at separate URIs. The group collection spans
two pages. GoFish v0.27.0 returns groups B and A, in that order, plus one
member-level 404. Group B maps LUN `"0007"` to volume 41 and numeric LUN
`0` to volume 09. Group A maps LUN `"2"` to the same volume 41. The Go test
calls each mapping's `Volume` method separately to verify the actual targets.
Discovery itself reads only the group pages and their members after the owner.

MoonRedfish exposes each declared target URI directly, keeps LUN text and null
array slots, and distinguishes missing, null and empty arrays. Its numeric test
also checks an exact integer from saved JSON above 2^53. The fixed Go comparison
covers the string and small integer inputs listed above.

```sh
moon test storage_group_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorage(GroupVolumeMappings|WithoutGroupDeclaration)$' .
```

## Pools allocated from a volume

In the [saved volume archive](../../tools/fixtures/volume-allocated-pools.json),
the volume declares an allocation collection, a providing pool and a separate
capacity-source link. GoFish v0.27.0 and MoonRedfish read the allocation
collection's two pages, retain pools B and A in order, and record one 404 at
the missing pool URI. B reports 9007199254740993 allocated bytes and A reports
Warning health. The request checks cover the volume, its two collection pages
and three pool members. Provider and nested allocation links receive no GETs.

A nonempty `@odata.id` takes precedence over `href`. A link with only `href`
can declare an empty collection. When there is no allocation URI, both readers
return nil items (`Null` in MoonRedfish) without reading another relationship.

```sh
moon test volume_allocated_pools_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeAllocatedPools' .
```

## Declared volume cache links

The [saved archive](../../tools/fixtures/volume-cache-links.json) contains three
ordinary Volumes. Volume 4 lists 9, an unavailable member and 2 in
`Links.CacheDataVolumes`. GoFish v0.27.0 and MoonRedfish return 9 then 2 and
attribute a single 404 to the missing URI. Listing them reads only those members.
A separate call on 9 follows its own `Links.CacheVolumeSource` to 4. Volume 2
declares a different source whose GET returns 404. Its membership in 4's list
supplies no fallback.

MoonRedfish's URI accessors distinguish absent fields, JSON null and explicitly
empty declarations. For those cases GoFish returns nil on resolution without a
GET. The source and list each use the ordinary Volume type.

```sh
moon test volume_cache_links_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeCache(Links|Declarations)$' .
```

## Declared storage group volumes

In the [shared archive](../../tools/fixtures/storage-group-mappings.json), group B
maps LUNs to volumes 41 and 09. Its legacy top-level `Volumes` array declares
09, an unavailable volume and 73. GoFish v0.27.0 `StorageGroup.Volumes()`
and MoonRedfish `group.volumes(client)` both retain 09 and 73 in order plus one
404 at the missing member URI. Volume 73 links back to group B. Reading the list
visits only the three advertised members after the group itself.

For absent, null and empty lists, both readers return nil items without a GET,
even with a populated LUN mapping. MoonRedfish's `volume_uris()` also exposes
those three declaration states before resolution.

```sh
moon test storage_group_volumes_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageGroup(VolumeMappings|DeclaredVolumes|UndeclaredVolumes)$' .
```

## Declared storage group hierarchy

Group B in the [synthetic archive](../../tools/fixtures/storage-group-mappings.json)
declares separate `Links.ChildStorageGroups` and `Links.ParentStorageGroups`
arrays. With GoFish v0.27.0 and MoonRedfish, the readable children are 9 then 2,
and the readable parents are 7 then 1. Each call reports its own middle member's
404 by URI. After loading B, each call reads only the three URIs for that direction,
including when a returned group links back to B. Group 2 declares no parent and
group 1 declares no child. Requesting those inverse lists makes no member reads.

```sh
moon test storage_group_hierarchy_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageGroupHierarchy$' .
```

## Declared storage group class of service

In the [shared fixture](../../tools/fixtures/storage-group-mappings.json), group B
declares `Links.ClassOfService` pointing to `batch`. GoFish v0.27.0 and
MoonRedfish read that URI once and preserve the version text `01.04.002`.
Neither follows the class's lines of service. Group A has a mapped volume with
its own class and the storage service advertises a default. Reading A's class
makes no further request. MoonRedfish reports `Missing` for A and `Null` for
group 1's explicit null. GoFish returns nil for both. Group 2 declares an
unavailable class and both clients return the target's HTTP 404.

```sh
moon test storage_group_class_of_service_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageGroupClassOfService$' .
```

## Volume consistency groups

Volume 73 in the [stored fixture](../../tools/fixtures/storage-group-mappings.json)
declares both a storage access group and three `Links.ConsistencyGroups` members.
GoFish v0.27.0 `Volume.ConsistencyGroups()` and MoonRedfish
`volume.consistency_groups(client)` return group 9 (`ApplicationConsistent`)
and group 2 (`CrashConsistent`) in order, with one 404 at the middle URI.
After loading the volume, only the three declared group URIs receive GETs.
Group 9 lists volume 09, but 09 declares no consistency groups. Reading 09's
membership fetches no groups.

```sh
moon test volume_consistency_groups_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeConsistencyGroups$' .
```

## Volumes declared by a consistency group

Group 9 in the [shared archive](../../tools/fixtures/storage-group-mappings.json)
declares three top-level `Volumes` links. GoFish v0.27.0 `ConsistencyGroup.Volumes()`
and MoonRedfish `group.volumes(client)` return volumes 73 and 09 in order and
report the middle URI's 404. After loading the group, both read only those three
URIs. Volume 73 declares groups 9 and 2. Group 2 has no `Volumes` declaration,
so reading its member list fetches nothing.

```sh
moon test volume_consistency_groups_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(ConsistencyGroupVolumes|VolumeConsistencyGroups)$' .
```

## Storage service group collections

The [synthetic service](../../tools/fixtures/storage-group-mappings.json)
advertises `Checkpoints` in `ConsistencyGroups` and `AccessSets` in
`StorageGroups`. Each collection has two pages and one unavailable first-page
member. GoFish v0.27.0 and MoonRedfish return consistency groups 9 then 2, and
storage groups B then A. Group 9 reports `ApplicationConsistent` and B retains
the LUN text `0007`. Each reader reports its own member's 404. The GET trace for
each call contains exactly two pages and three advertised members. An absent,
null or empty collection link produces no GETs. GoFish marks `StorageGroups`
deprecated in StorageService v1.6. Neither reader substitutes `Connections`.

```sh
moon test storage_service_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageService(GroupCollections|UndeclaredGroups)$' .
```

## Storage service endpoint groups

The [synthetic service](../../tools/fixtures/storage-group-mappings.json)
advertises `PortSets` through its top-level `EndpointGroups` link. GoFish
v0.27.0 and MoonRedfish retain G7 (Set seven, `Target`) and G1 (Set one,
`Initiator`) in order across two pages. Each reports a 404 at the intervening
member URI. After loading the service, the GET trace contains only the two
pages and three member URIs, even though G7 advertises endpoints and connections.
With only the older client/server group catalogs present, the modern reader
makes no requests. MoonRedfish also preserves explicit `Client` and `Server`
role text and distinguishes a missing `GroupType` from null.

```sh
moon test storage_service_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageService(GroupCollections|UndeclaredGroups)$' .
```

## Saved storage service connections

The service in the [saved inventory](../../tools/fixtures/storage-group-mappings.json)
advertises `RecordedPaths` as its `Connections` collection. GoFish v0.27.0 and
MoonRedfish retain C7 and C2 across two pages and report one 404 for the middle
member. C7 has type `Storage`. Its initiator group references end in G3 and G1
in that order, and its target group reference ends in G7. G3 has no saved
group record. The Go comparison decodes these declarations with `schemas.Links`
from the same saved member JSON. The request traces contain only the service,
two collection pages and three record URIs. C2's empty initiator list and
explicitly null target list remain distinct in MoonRedfish.

```sh
moon test storage_service_connections_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageServiceConnectionRecords$' .
```

## Declared endpoint group members

In the [saved fixture](../../tools/fixtures/storage-group-mappings.json), G7
declares E7, an unavailable member and E2 under `Links.Endpoints`. GoFish
v0.27.0 and MoonRedfish return E7 (FC) and E2 (SAS) in that order and retain
the middle member's URI with its 404. Both traces contain only the group and
its three declared member URIs. G7 also has a connection link, and E7 references
a peer. Neither adds another read. In MoonRedfish the URI accessor preserves
missing, null and empty declarations. Each produces zero member reads.

```sh
moon test endpoint_group_members_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestEndpointGroupDeclaredMembers$' .
```

## Reported endpoint connected entities

In the [saved service](../../tools/fixtures/storage-group-mappings.json), E9
reports a target followed by an initiator. The target lists NSID `0088`, a
vendor label with surrounding spaces, and NSID `0088` again. The initiator
lists that same NSID once. The endpoint's own UUID remains on its separate
identifier list. E3's entity reports the NSID and a drive type but omits its
role. GoFish v0.27.0 decodes that role as an empty string; MoonRedfish returns
`Missing`. Both comparisons read saved records. E9's target link has no
captured resource.

```sh
moon test endpoint_connected_entities_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestEndpointConnectedEntities$' .
```

## Reported port MTU and speed limits

[DMTF NetworkPort v1.4.3](https://redfish.dmtf.org/schemas/v1/NetworkPort.v1_4_3.json) defines `PortMaximumMTU` as the largest MTU configurable on the port. [Port v1.18.0](https://redfish.dmtf.org/schemas/v1/Port.v1_18_0.json) defines `MaxSpeedGbps` as the maximum unidirectional speed for the port as configured, including protocol overhead.

The [saved adapter](../../tools/fixtures/dimm-processors.json) reports a 9000-byte MTU limit and a 9216-byte frame limit on legacy P9. Legacy P1 omits its MTU limit. Modern P1 reports a maximum of 12.5 Gbit/s and a current speed of 2.5 Gbit/s. Modern P2 explicitly reports a null maximum while listing a 25 Gbit/s capability. GoFish v0.27.0 returns nil for the omitted and null limits. The [offline example](../../examples/port_speeds/main.mbt) displays them separately.

```sh
moon test port_link_status_test.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(NetworkAdapterPortCollections|ModernPortReportedState)$' .
```

## Legacy port link technology and flow control

[DMTF NetworkPort v1.4.3](https://redfish.dmtf.org/schemas/v1/NetworkPort.v1_4_3.json) defines `ActiveLinkTechnology` as the configured technology and distinguishes the local IEEE 802.3x setting from the negotiated Ethernet behavior. The [saved P1](../../tools/fixtures/dimm-processors.json) reports Ethernet, local `TX_RX` and negotiated `RX`. P9 lists Ethernet and Fibre Channel capabilities, omits its configured technology, reports local `FuturePause` and has a null negotiated result. GoFish v0.27.0 preserves the future string and returns an empty string for the omitted and null fields. The [packaged example](../../examples/port_speeds/main.mbt) displays those two cases separately.

```sh
moon test network_port_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkAdapterPortCollections$' .
moon run examples/port_speeds --frozen --target native -- tools/fixtures/dimm-processors.json /redfish/v1/Chassis/enclosure/NetworkAdapters/basic
```

## Port frame size and signal detection

GoFish v0.27.0 identifies DMTF [NetworkPort v1.4.3](https://redfish.dmtf.org/schemas/v1/NetworkPort.v1_4_3.json) and [Port v1.18.0](https://redfish.dmtf.org/schemas/v1/Port.v1_18_0.json). Both report the port's supported maximum frame size. On NetworkPort, signal detection concerns enough signal on enough lanes to establish a link. On Port, it concerns a signal appropriate for the link technology.

In the [saved inventory](../../tools/fixtures/dimm-processors.json), legacy P9 reports 9216 bytes and a detected signal while down. Legacy P1 omits both properties while up. Modern P1 reports 4096 bytes and a null signal, and modern P2 reports a null frame size and an explicit false signal. GoFish yields nil for missing or null frame sizes and false for missing or null booleans. The [offline example](../../examples/port_speeds/main.mbt) distinguishes these reports.

```sh
moon test port_link_status_test.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(NetworkAdapterPortCollections|ModernPortReportedState)$' .
```

## Modern port identity, medium and protocol

The [pinned GoFish v0.27.0 Port definition](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/port.go#L543-L552) identifies DMTF Port v1.18.0 and dates `PortMedium` to v1.2.0. The [saved inventory](../../tools/fixtures/dimm-processors.json) reports `port-only-07`, `Optical` and `NVMeOverFabrics` on resource `P1`, whose current link technology is `InfiniBand`. On `P2`, both readers preserve hardware ID `0007` and protocol `FutureFabric`. GoFish decodes its null medium as an empty string. MoonRedfish retains explicit null, omission and reported empty strings separately.

```sh
moon test port_link_status_test.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestModernPortReportedState$' .
moon run examples/port_speeds --frozen --target native -- tools/fixtures/dimm-processors.json /redfish/v1/Chassis/enclosure/NetworkAdapters/peer
```

## Modern port operational state

GoFish v0.27.0's [pinned Port definition](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/port.go#L483-L502) identifies [DMTF Port v1.18.0](https://redfish.dmtf.org/schemas/v1/Port.v1_18_0.json). `LinkState` records the desired state, `LinkStatus` the link report, and top-level `LinkNetworkTechnology` the current technology. `Status` belongs to the port resource.

In the [saved inventory](../../tools/fixtures/dimm-processors.json), basic/P1 reports `Enabled`, `LinkUp` and `InfiniBand`. Its own status reports `Updating`, `Warning` and a `Critical` rollup. Peer/P2 reports an explicit null desired state and `FutureLinkReport`. It omits current technology while listing Ethernet in a capability row. Its status has a null state, `FutureHealth` and no rollup. GoFish retains the unknown strings and returns zero-value strings for the omitted or null fields. The MoonRedfish [offline example](../../examples/port_speeds/main.mbt) distinguishes both cases.

```sh
moon test port_link_status_test.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestModernPortReportedState$' .
```

## Reported port speed capabilities

The [saved adapter](../../tools/fixtures/dimm-processors.json) declares two separate collections. Its legacy P9 reports current speed 0 Mbps and Ethernet capabilities of 1000 and 10000 Mbps. The Fibre Channel row omits its speed list. Legacy P1 reports 1000 Mbps and omits its capabilities. Modern P1 reports current speed 2.5 Gbps, an Ethernet list of 1, 2.5 and 10 Gbps, and an empty InfiniBand list. Both GoFish v0.27.0 and MoonRedfish keep the reported rows in order. The packaged [SDK example](../../examples/port_speeds/main.mbt) reads this archive offline and reports the missing legacy member alongside readable ones.

The pinned sources identify DMTF NetworkPort v1.4.3 and Port v1.18.0. This comparison covers `SupportedLinkCapabilities[].CapableLinkSpeedMbps` and `LinkConfiguration[].CapableLinkSpeedGbps` with the technology on each row. Negotiation flags, configured restrictions and the standalone maximum speed are outside this mapping.

```sh
moon test port_speed_capabilities_test.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkAdapterPortCollections$' .
```

## Reported legacy port status and addresses

In the [saved legacy port collection](../../tools/fixtures/dimm-processors.json), P9 reports link `Down`, state `Enabled`, health `OK` and rollup `Warning`. Its three address entries retain their mixed case, order and duplicate. P1 reports link `Up` and omits both properties. MoonRedfish returns `Missing` for both on P1. GoFish v0.27.0 decodes empty status strings and a nil address slice. The collection request traces contain only the advertised pages and members. The MoonRedfish fixture checks explicit nulls and empty lists separately.

```sh
moon test network_port_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkAdapterPortCollections$' .
```

## Separate network adapter port collections

The [saved adapter](../../tools/fixtures/dimm-processors.json) declares `NetworkPorts` at `LegacySockets` and `Ports` at a different URI. In GoFish v0.27.0 and MoonRedfish, the legacy call returns P9 and P1 across two pages, with a 404 for the intervening member. Their physical labels are `09` and `01`, their link states are `Down` and `Up`, and their reported speeds are 0 and 1000 Mbps. A separate modern call returns its own P1 at 2.5 Gbps. Each request trace contains only the chosen collection and its members.

With just one link declared, calling the other reader makes zero collection requests. For an absent or null link, GoFish returns a nil slice and MoonRedfish returns `Null` items with no failures.

```sh
moon test network_port_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkAdapterPortCollection' .
```

## Reported network adapter identifiers

In the [saved chassis inventory](../../tools/fixtures/dimm-processors.json), `io` reports a mixed-case UUID, an NAA name and the same UUID again. `peer` reports that UUID once. Both GoFish v0.27.0 and the packaged MoonRedfish SDK retain the two adapter records and their ordered lists. The remaining adapter, `basic`, has identifiers on its inline controller and a port with its own `PortId`. Its adapter identifiers remain absent (nil in GoFish and `Missing` in MoonRedfish). The GoFish trace contains the chassis, collection and three adapter reads.

```sh
moon test network_adapter_identifiers_test.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestNetworkAdapterIdentifiers$' .
```

## Reported endpoint identifiers

In the [saved service](../../tools/fixtures/storage-group-mappings.json), E9
reports a mixed-case UUID, a vendor label with surrounding spaces and the same
UUID again. E7 reports that UUID once. GoFish v0.27.0 and MoonRedfish return
the two endpoint records in page order and preserve each list. E3 reports an
NSID only on a connected entity. Its own identifiers are absent (a nil slice
in GoFish and `Missing` in MoonRedfish). The MoonRedfish accessor uses only the
saved endpoint and preserves explicit null, empty arrays and nullable rows.

```sh
moon test endpoint_identifiers_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageServiceEndpoints$' .
```

## Storage service endpoint collection

The [saved service](../../tools/fixtures/storage-group-mappings.json) advertises
`ManagedPorts` through its top-level `Endpoints` link. GoFish v0.27.0 and
MoonRedfish retain E9 (SAS) on page one and E7 (FC) on page two, plus one
404 for the intervening member. Each reads the service, two pages and three
member URIs. The separate G7 group declares E7 and E2. Listing service endpoints
leaves that group and E7's peer unread. An omitted, null or empty link object
produces no collection reads.

```sh
moon test storage_service_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageServiceEndpoints$' .
```

## Storage group client and server endpoint groups

Storage group B in the [saved inventory](../../tools/fixtures/storage-group-mappings.json)
declares G5, a missing client group and G1 in `ClientEndpointGroups`. Its
`ServerEndpointGroups` array declares G7, a different missing group and G4.
GoFish v0.27.0 and MoonRedfish return the two readable groups on each side in
order and one 404 at that side's missing URI. Each call reads only its three
declared groups. G7 also declares endpoints and a connection. Both remain
unread. G4 omits `GroupType`. MoonRedfish returns `Missing` and GoFish returns
its empty-string default. Missing, null and empty declarations make no member
reads in either client.

```sh
moon test storage_group_endpoint_groups_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageGroupEndpointGroups$' .
```

## Declared volume connection records

Volume 73 in the [saved inventory](../../tools/fixtures/storage-group-mappings.json)
declares C2, a missing record, and C7 in its top-level `Connections` array.
GoFish v0.27.0 and MoonRedfish each return C2 followed by C7 and identify
the middle URI's 404. The service catalog in the same archive lists C7 first.
The volume trace contains only the volume and its three declared record URIs.
C7's reported target group remains a reference. Missing, null and empty
declarations require zero member reads. MoonRedfish's URI accessor distinguishes
all three states.

```sh
moon test volume_connections_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeDeclaredConnections$' .
```

## Declared volume client endpoints

Volume 73 in the [saved inventory](../../tools/fixtures/storage-group-mappings.json)
lists E9, an uncaptured endpoint and E3 in `Links.ClientEndpoints`. GoFish
v0.27.0 and MoonRedfish both return E9 (SAS) followed by E3 (FC), with a 404
at the middle URI. The trace contains the volume and its three declared endpoint
URIs. E3's peer and the volume's separate connection records remain unread.
An omitted, null or empty declaration requires zero member reads. The MoonRedfish
URI accessor distinguishes all three states.

```sh
moon test volume_client_endpoints_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeDeclaredClientEndpoints$' .
```

## Declared storage service host

In the [saved inventory](../../tools/fixtures/storage-group-mappings.json), the
service `site` declares `/redfish/v1/Systems/storage-node-4` in `Links.HostingSystem`.
GoFish v0.27.0 and MoonRedfish read that URI once and return the host's identity,
name and reported resource type. Its child storage collection stays unread.
The service `standby` declares a different, uncaptured host. Both readers return
its 404 after one lookup. Missing, null and empty links trigger no host lookup.
MoonRedfish also distinguishes a missing declaration from an explicit null.

```sh
moon test storage_service_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageServiceHostingSystem$' .
```

## Declared volume storage groups

In the [saved inventory](../../tools/fixtures/storage-group-mappings.json), volume
73 declares A, an unavailable group and B in `Links.StorageGroups`. GoFish
v0.27.0 and MoonRedfish return A then B, with one 404 keyed by the missing
URI. The trace stops after reading the three declared groups. B retains the
inline LUN `"0007"` mapping to volume 41. Neither that mapping nor B's list of
volumes causes a further read.

Volume 09 occurs in B's volume list, and both groups map LUNs to volume 41.
Neither volume declares storage groups. In both clients, asking for the groups
of 09 or 41 issues zero group reads. MoonRedfish additionally distinguishes
missing, null and empty declarations before lookup.

```sh
moon test storage_group_volumes_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(VolumeDeclaredStorageGroups|StorageGroupDeclaredVolumes|StorageGroupVolumeMappings)$' .
```

## Modern storage controller asset strings

The saved collection test gives one standalone controller five distinct asset
strings with leading zeros and surrounding spaces. A second controller omits
all five, while a legacy embedded row with the same local ID has its own values.
The second controller's fields remain missing. GoFish v0.27.0 decodes the five
standalone fields as Go strings, so omitted, null and empty strings all decode
to `""`. MoonRedfish preserves each property's presence.
[DMTF StorageController v1.11.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_11_0.json)

```sh
moon test storage_controllers_test.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestSavedModernControllerAssetStrings$' .
```

## Reported storage controller identifiers and location

In the [saved inventory](../../tools/fixtures/controller-inventory.json),
controller A reports NSID `0007`, a vendor label, and the same NSID again.
Its reported bay label has surrounding spaces and its context is `Drawer 02`.
Controller B omits both fields. The volume declares its own identifier and the
chassis reports a different service label. GoFish v0.27.0 keeps B's identifiers
nil and its location strings empty. MoonRedfish preserves missing fields,
explicit null and empty values. Both inventory paths keep controller records
separate from the related assets.

```sh
moon test storage_controller_location_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedControllerInventory$' .
```

## Reported drive locations

In the [saved shelf](../../tools/fixtures/chassis-drives.json), drive B declares
two legacy locations in order, `B-2` then `B-1`. Its `PhysicalLocation` reports
a different label with surrounding spaces and the context `Drawer B`. Drive A
has only the singular object. Drive L has only a legacy row. The chassis has
its own label. GoFish v0.27.0 decodes the two drive properties separately.
Its Drive schema marks the array deprecated and introduces the singular object
at v1.4.0.

MoonRedfish keeps missing, null and empty declarations distinct, including
null array rows and a present location object with omitted fields. Both drive
accessors use the same label and context decoder as storage controllers.

```sh
moon test drive_locations_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDriveLocations$' .
```

## Reported drive identifiers

In the [saved chassis](../../tools/fixtures/chassis-drives.json), drive B reports
NSID `0007`, a vendor label with surrounding spaces, and the same NSID again.
Drive A reports that NSID once. GoFish v0.27.0 and MoonRedfish preserve both
drives and their ordered values. Drive L omits the array. GoFish returns a nil
slice for L. MoonRedfish uses the same three-state decoder as volumes for the
array and its rows, including the individual name and format fields.

```sh
moon test drive_identifiers_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestDriveIdentifiers$' .
```

## Reported volume identifiers

Volume 73 in the [synthetic inventory](../../tools/fixtures/storage-group-mappings.json)
reports four ordered name/format pairs. The mixed-case UUID appears twice,
the NSID keeps its leading zeros, and a vendor-defined format accompanies a
name with surrounding spaces. GoFish v0.27.0 and MoonRedfish preserve all four
pairs. Volume 41 reports the same NSID and remains a separate volume.

MoonRedfish distinguishes a missing array, null and an empty list. It keeps null
rows and the separate presence of each string. GoFish decodes a missing or null
array as a nil slice, an empty array as a non-nil empty slice, and null rows or
omitted/null strings into their Go zero values.

```sh
moon test volume_identifiers_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeIdentifiers$' .
```

## Reported volume replica role and state

In the [saved inventory](../../tools/fixtures/storage-group-mappings.json),
volume 73 reports `Target` and `Unsynchronized`, although its requested state
is `Synchronized`. Volume 41 reports only a requested state and 100 percent
progress. Its role and current state are missing in MoonRedfish and decode
to empty strings in GoFish v0.27.0. Volume 09 omits the whole object.
GoFish marks `ReplicaRole` deprecated and still decodes the reported text.
The SDK uses the saved volume alone, including when a source reference is present.

```sh
moon test volume_replication_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeReplicaInfo$' .
```

## Reported consistency group replica role and state

In the [saved inventory](../../tools/fixtures/storage-group-mappings.json),
consistency group 9 reports role `Target` and current state `Suspended`.
It requests `Synchronized`, and its member volume 73 reports `Unsynchronized`.
Reading the group's inline fields requires neither the member nor its source
replica. Group 2 omits `ReplicaInfo`; MoonRedfish returns `Missing` and
GoFish v0.27.0 decodes the two string fields to their empty defaults.

```sh
moon test volume_consistency_groups_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestConsistencyGroupReplicaInfo$' .
```

## Reported replica progress and sync maintenance

[StorageReplicaInfo v1.4.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageReplicaInfo.v1_4_0.json)
defines `PercentSynced` as a nullable integer percentage. A group reports the
mean across its members; MoonRedfish reads the published value directly.
`SyncMaintained` is a nullable boolean with a schema default of false. The SDK
preserves whether each field was supplied. GoFish v0.27.0 decodes missing and
null progress to a nil pointer and missing or null maintenance to false.

In the [saved inventory](../../tools/fixtures/storage-group-mappings.json),
the group reports `Mixed` and 50 percent. One member is absent from the
archive. The captured snapshot independently reports `Synchronized`,
100 percent and explicit false for ongoing synchronization.

```sh
moon test volume_consistency_groups_wbtest.mbt --frozen --target native --deny-warn
moon test volume_replication_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedReplicaProgress$' .
```

## Reported replica type and requested state

[StorageReplicaInfo v1.4.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageReplicaInfo.v1_4_0.json)
defines separate nullable fields for the replication type and the last desired
state. The schema calls for a null requested state when the relationship
reaches its target. The SDK preserves the value present in the capture.

In the [saved inventory](../../tools/fixtures/storage-group-mappings.json),
group 9 reports `Mirror`, current `Suspended` and requested `Synchronized`.
The snapshot reports `Snapshot`, current `Synchronized` and an explicit null
request. Volume 41 requests `Synchronized` while omitting its type and current
state. GoFish v0.27.0 decodes these strings and maps absent or null values
to empty strings. MoonRedfish retains the separate field states.

```sh
moon test volume_replication_wbtest.mbt --frozen --target native --deny-warn
moon test volume_consistency_groups_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestReportedReplicaTypeAndRequest$' .
```

## Reported consistency group status

[Swordfish ConsistencyGroup v1.1.1](https://redfish.dmtf.org/schemas/swordfish/v1/ConsistencyGroup.v1_1_1.json)
uses the standard resource status for the group. In the
[saved inventory](../../tools/fixtures/storage-group-mappings.json), group 9
reports `Enabled`, health `OK` and rollup `Critical`. Its member volume 73
reports `StandbyOffline` and `Warning`. The group retains its reported
values when a member is unavailable. Group 2 omits status; MoonRedfish
keeps it missing and GoFish v0.27.0 yields empty strings for the three fields.
The group named `mixed` supplies replication state and progress only.

```sh
moon test volume_consistency_groups_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestVolumeConsistencyGroups$' .
```

## Reported storage group status

[Swordfish StorageGroup v1.6.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageGroup.v1_6_0.json)
declares the standard resource status on the group itself. In the
[synthetic inventory](../../tools/fixtures/storage-group-mappings.json),
storage group B reports `Enabled`, health `OK` and rollup `Warning`. Its
parent 7 reports `Disabled` and `Critical`; volume 73 reports
`StandbyOffline` and `Warning`. Group A and child 9 omit status.
MoonRedfish returns `Missing` for each absent status object. GoFish v0.27.0
decodes the three absent status strings to their zero values.

```sh
moon test storage_group_inventory_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^Test(VolumeDeclaredStorageGroups|StorageGroupHierarchy)$' .
```

## Reported connection and endpoint status

[Connection v1.4.0](https://redfish.dmtf.org/schemas/v1/Connection.v1_4_0.json)
and [Endpoint v1.8.2](https://redfish.dmtf.org/schemas/v1/Endpoint.v1_8_2.json)
each declare a resource status. In the [saved inventory](../../tools/fixtures/storage-group-mappings.json),
connection C7 reports `Enabled`, health `OK` and rollup `Warning`. Its
target endpoint E7 reports `Disabled`, health `Critical` and rollup
`Critical`. Connection C2 also declares E7 as a target and omits status.
Endpoint E9 omits status too. MoonRedfish preserves the missing status objects;
GoFish v0.27.0 yields empty strings for their absent status fields. Each
collection test checks the requested paths, paged members and individual 404.

```sh
moon test storage_service_connections_wbtest.mbt --frozen --target native --deny-warn
moon test endpoint_group_members_wbtest.mbt --frozen --target native --deny-warn
go -C tools/gofish test -mod=readonly -count=1 -run '^TestStorageService(Endpoints|ConnectionRecords)$' .
```

## Reproduce with synthetic fixtures / 使用合成夹具复现

From the checkout root, run any harness linked in the table with the MoonBit
toolchain and pinned Go dependencies described in [CONTRIBUTING](../../CONTRIBUTING.md).
The current harnesses may cover more cases than the historical result for a batch.
The historical replay inputs under [tools/fixtures](../../tools/fixtures) contain the
synthetic cases, wire responses and expected observations the harnesses read.

在检出根目录运行表中脚本。工具链与固定 Go 依赖见[贡献指南](../../CONTRIBUTING.md)。
现行脚本可能包含比历史批次更多的用例。历史重放输入仅包含脚本使用的合成用例、响应与预期观测。

```sh
python3 tools/test_account.py
moon run tools/test_account_navigation.mbtx
moon run tools/test_account_mfa.mbtx
moon run tools/test_typed_collections.mbtx
moon run tools/test_key_collection.mbtx
moon run tools/test_certificate_navigation.mbtx
moon run tools/test_service_links.mbtx
```

Use `--report FILE` with the Python harnesses or pass `FILE` to the MoonBit
harnesses to save a local run. Reports can contain local execution metadata.

Python 脚本用 `--report FILE`，MoonBit 脚本用位置参数 `FILE` 保存本次结果。报告可能包含本机执行元数据。
