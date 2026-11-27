# Typed inventory / 类型化资产与健康信息

This guide covers **0.2.0**. Sections marked “Unreleased” describe additions since 0.1.0.
All device operations below are GETs. Authentication still creates and deletes
only this client's session. No physical BMC has been tested.

本指南适用于 **0.2.0**。标记为“未发布”的章节记录自 0.1.0 以来新增的能力。
下列设备操作均为 GET；认证仍仅创建和删除客户端自己的会话。尚未验证真实 BMC。

## Read a resource / 读取资源

`systems()`, `chassis()` and `managers()` retain their existing `Array[Resource]`
return types. Call `resource.system_info()`, `.chassis_info()` or `.manager_info()`
for common asset, power and status properties. The views retain `resource`, including
its URI and original parsed `json`. They do not print or redact identifiers for you.
Use the view matching the resource you fetched: these are selected-field parsers,
not schema-version validators. Embedded Fan/PowerSupply entries retain `json`; standalone
modern resources additionally retain `resource: Some(original)`, including the request
URI even when the response omits `@odata.id`. Embedded entries use `resource: None`.

上述三种清单 API 保持原有返回类型。调用对应的类型化方法获取常用资产、电源及状态字段。
视图保留原始 `Resource`，包括 URI 和完整解析后 JSON；库不会代替应用输出或脱敏标识。
调用者应选用与资源对应的视图：这是选定字段解析器，不是 schema 版本验证器。
嵌入的 Fan/PowerSupply 保留 json；现代独立资源另保留 resource: Some(original)，即使
响应未给出 @odata.id 也能保留请求 URI。嵌入条目的 resource 为 None。

| View / 视图 | Selected data / 选定字段 |
| --- | --- |
| `SystemInfo` | Manufacturer, model, serial/part/asset tag, UUID, hostname, BIOS, power, physical and logical processor counts, volatile and persistent memory GiB, status / 厂商、型号、标识、BIOS、电源、物理与逻辑处理器数量、易失性与持久内存 GiB、状态 |
| `ChassisInfo` | Manufacturer, model, serial/part/asset tag, UUID when reported, chassis type, power, status / 厂商、型号、标识、报告时的 UUID、机箱类型、电源、状态 |
| `ManagerInfo` | Manufacturer, model, serial, UUID, manager type, firmware, power, status / 厂商、型号、标识、管理器类型、固件、电源、状态 |
| `Processor` | Socket, manufacturer, model, type, architecture, instruction set, total and enabled cores, thread count, maximum MHz, status / 插槽、厂商、型号、类型、架构、指令集、总核数与启用核数、线程数、最大 MHz、状态 |
| `Memory` | Manufacturer, serial/part, locator, device type, capacity in MiB, reported operating speed (MHz or MT/s), status / 厂商、标识、位置、设备类型、容量（MiB）、运行速率（MHz 或 MT/s）、状态 |
| `Thermal` | Optional temperature and fan arrays / 可选温度与风扇数组 |
| `Power` | Optional supply and power-control arrays / 可选电源及功耗控制信息数组 |
| `Sensor` | Reading, reported units, reading type, status / 读数、报告单位、读数类型、状态 |

`SystemInfo.logical_processor_count` reads `ProcessorSummary.LogicalProcessorCount`
as `Field[UInt64]`. A missing or null summary or count yields `Null`. An explicit
zero is preserved. `SystemInfo.processor_count` reads the physical processor count
from `ProcessorSummary.Count`.

`SystemInfo.logical_processor_count` 以 `Field[UInt64]` 读取逻辑处理器数。汇总或字段缺失、
显式 null 时返回 `Null`，保留显式的零。`SystemInfo.processor_count` 读取物理处理器数。

`SystemInfo.total_persistent_memory_gib` reads the reported
`MemorySummary.TotalSystemPersistentMemoryGiB` in GiB as `Field[Double]`.
A missing or null summary or field yields `Null`. Present values must be finite,
and fractional GiB and explicit zero are preserved. `SystemInfo.total_memory_gib`
reads volatile memory capacity.

`SystemInfo.total_persistent_memory_gib` 以 `Field[Double]` 读取持久内存容量，单位为 GiB。
汇总或字段缺失及显式 null 返回 `Null`。非空值须为有限数，保留小数和显式的零。
`SystemInfo.total_memory_gib` 读取易失性内存容量。

`Processor.total_enabled_cores` reads the reported `TotalEnabledCores` as
`Field[Int64]`. An omitted or null value yields `Null`, and an explicit zero
is preserved. `Processor.total_cores` reports `TotalCores`, which includes
disabled cores.

`Processor.total_enabled_cores` 以 `Field[Int64]` 读取设备报告的启用核数。
缺失或显式 null 返回 `Null`，保留显式的零。`Processor.total_cores` 读取包含禁用核心的总核数。

`Memory.operating_speed_mhz` retains the value of `OperatingSpeedMhz`. A DDR5
module reporting 5600 runs at 5600 MT/s. Devices transferring once per bus
clock report MHz. Both this field and `Memory.capacity_mib` take whole numbers
and expose them as `Field[Double]`. For exact large integers beyond Double
precision, use the numeric spelling retained in the wire JSON.
[DMTF Memory v1.23.0](https://redfish.dmtf.org/schemas/v1/Memory.v1_23_0.json)

`Memory.operating_speed_mhz` 保留设备报告的 `OperatingSpeedMhz` 数值。DDR5 报告
5600 表示 5600 MT/s。每个总线时钟传输一次的设备以 MHz 报告。该字段与
`Memory.capacity_mib` 均接受整数，类型为 `Field[Double]`。需要读取超出双精度表示能力
的大整数时，可使用响应 JSON 保留的数字原文。

`Health` retains `State`, `Health`, and `HealthRollup` independently. A missing Health
is not OK; a State of Absent is not a zero measurement. Unknown strings are preserved
without mapping them to a guessed enum or an aggregate health judgement.

`Health` 分别保留三个状态字段。缺失 Health 不等于 OK，State 为 Absent 不等于测量值为零。
未知字符串原样保留，不猜测枚举或汇总健康结论。

## Resource ETag metadata / 资源 ETag 元数据

`Resource::get_etag()` returns the JSON `@odata.etag` or, when absent, a captured HTTP `Etag`
with the `-gzip` suffix removed. `set_etag()` changes metadata only, not `Resource.json`.
`headers()` emits `If-Match` when an ETag exists and matching is enabled. Enabling
`strip_etag_quotes(true)` strips surrounding quotes and updates stored state; disabling match
with `disable_etag_match(true)` suppresses the header. Reload/Refresh, raw 304 responses,
conditional GETs and mutations are not implemented by this metadata API.

Resource::get_etag() 优先返回 JSON ETag，缺失时使用清理 gzip 后缀的 HTTP ETag。set_etag()
只修改元数据，不改原始 JSON。headers() 按 ETag 和匹配开关生成 If-Match；去引号会更新保存
状态，禁用匹配则省略请求头。该接口不包含 Reload/Refresh、原始 304、条件 GET 或写操作。

`resource.refresh(client)` uses the current ETag as `If-None-Match`, or reloads without a
condition when absent. `resource.reload(client, headers=...)` accepts explicit conditional
headers. Both return `ReloadResult`: a fresh resource with `error=None` on success, the
original resource with `NotModified` on 304, and the original resource with the captured error
on other failures. `is_412_precondition_failed(error)` identifies HTTP 412. Query options and
raw response APIs remain open.

refresh 在有 ETag 时发送 If-None-Match，否则无条件重新读取；reload 支持显式条件头。
ReloadResult 成功时返回新资源，304 或其他错误时保留原资源及对应错误。412 分类仅识别
HTTP 412。查询选项和原始响应 API 未闭合。

## Raw responses / 原始响应

`client.get_response(path, headers=...)` returns `HttpResult` without JSON decoding.
`HttpResponse` exposes bounded `status`, `headers` and `body`; only 200/201/202/204 count as
ordinary success. A 304 preserves the response and returns `NotModified`, while other errors
return no raw response and use the minimized HTTP error. An empty path uses `DefaultServiceRoot`.
Generic resource GET follows the same status rules. Arbitrary methods, raw write bodies and
multipart remain outside the read-only scope.

get_response 返回不强制解析 JSON 的 HttpResult，HttpResponse 提供有界状态、响应头和正文。
普通成功仅接受 200/201/202/204；304 保留响应并返回 NotModified，其他错误无原始结果且使用
受限 HTTP 错误。空路径使用默认 ServiceRoot，资源 GET 使用同一规则。任意方法、写请求正文
和 multipart 仍超出只读范围。

## Query options / 查询选项

`APIFilter` supports ordered `with_skip`/`with_top`, `set_filter` and `clear_filter`.
`QueryGroup` separates collection and resource expansion. `Client::new` accepts
`default_query_options`, applied before caller options; `get_settings()` exposes them.
`get_collection_objects(path, decode, query=...)` applies caller expansion to the first page,
uses inline expanded members, and retries failed expanded reads without expand when fallback is
enabled. Continuation pages drop caller options but keep client defaults. The pinned GoFish
baseline's extra `?` on an existing query is retained rather than silently adopting the later fix.

APIFilter 支持有序 skip/top、重置和清空。QueryGroup 分离 collection/resource 展开选项，
Client::new 的 default_query_options 先于调用方选项。集合读取首页展开并按需回退，后续页
丢弃调用方选项但保留客户端默认值。既有查询串后再追加 ? 的基线行为保持，不擅自采用后续
上游修复。原始响应 API 未闭合。

## Missing, null and zero / 缺失、null 与零

Reported selected values use `Field[T]` (derived VirtualMedia action-advertisement flags
are plain Bool, described below):

- `Missing`: the property is absent.
- `Null`: the property, or a containing summary object, is explicit JSON null.
- `Value(value)`: a real value, including zero, an empty string or an empty array.

类型化字段使用上述三态，缺失、显式 null、真实值严格区分。嵌套摘要父对象为 null 时，
其选定字段返回 Null；父对象存在但子字段缺失则为 Missing。零、空字符串和空数组都是有效值。

`field.value()` intentionally collapses Missing and Null into `None` for applications
that do not need that distinction. Existing `Resource.id`, `.name`, `.resource_type`
and `.string()` keep their prior `Option` contract; inspect `resource.json` if their
missing/null distinction matters. Raw JSON also preserves OEM and unmodeled fields.

Account/role (batch 10) and ActionInfo (batch 11) views follow the fixed GoFish decoder: absent/null scalar
strings and booleans become Value("") / Value(false), absent/null string slices become
Null (Go nil), and null string elements become empty strings. Those views retain the
Field wrapper but no longer expose raw presence through it; inspect resource.json instead.
Other existing families keep their recorded contracts until their alignment is implemented.

账户/角色（批次 10）与 ActionInfo（批次 11）按固定 GoFish 解码：缺失/null 标量返回 Value(空字符串/false)，
缺失/null 字符串列表返回 Null（Go nil），列表 null 成员转为空字符串。Field 外形保留，
这些视图的原始存在性须查 resource.json；其余资源族仍按各自已有契约，不冒称已迁移。

`value()` 是调用方主动选择的简化接口，会把 Missing 和 Null 合并为 None。既有 Resource
标识及字符串接口维持原 Option 契约，需区分时检查原始 JSON；OEM 和未建模字段也完整保留。

Malformed selected field types fail with `InvalidResponse`, not Missing. Numeric
readings must be finite. Counts are nonnegative Int32 integers. Measurements retain
reported units: legacy Celsius, RPM/Percent, watts, MiB/GiB and MHz are not silently
converted. Modern `Sensor.reading_units` retains the supplied unit string, and
`Fan.speed_percent.reading` is percent; it is not the legacy RPM `Fan.reading`.
This is not a complete range or cross-field schema validation.

选定字段类型错误会报错，不伪装成缺失。数值必须有限，数量为非负 Int32 整数。测量值
保留原单位，不悄然换算。现代 Sensor 保留服务端单位，Fan 的 SpeedPercent.Reading 是
百分比，不冒充传统风扇 Reading 的 RPM。本实现不执行完整范围或跨字段 schema 验证。

`Processor.max_speed_mhz` and the embedded `Thermal.Fans[].Reading` require
whole numbers in their reported units. A modern fan can report a fractional
percentage in `SpeedPercent.Reading`.
[Processor v1.22.0](https://redfish.dmtf.org/schemas/v1/Processor.v1_22_0.json)
and [Thermal v1.7.3](https://redfish.dmtf.org/schemas/v1/Thermal.v1_7_3.json)

`Processor.max_speed_mhz` 和传统 `Thermal.Fans[].Reading` 按各自单位读取整数。
现代风扇的 `SpeedPercent.Reading` 保留小数百分比。

To inspect a saved standalone fan, select its record in the archive:

```sh
moon run examples/hardware --frozen --target native -- --fan-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1
```

The synthetic fan reports 6000 RPM through `rated_speed_rpm()` and 4000 RPM
through `rated_secondary_speed_rpm()`. Its primary speed reading is 50%.
The secondary excerpt reports 25.3125% in `sensor.reading` and 1012.5 RPM in
`speed_rpm`. The separate `power_watts()` excerpt reports 18.75 W for the
whole fan. Each measurement preserves its own missing, null or zero value.
[DMTF Fan v1.6.0](https://redfish.dmtf.org/schemas/v1/Fan.v1_6_0.json)

To display the bundled synthetic fan's asset identifiers, run from the
repository root or the root of the unpacked package:

```sh
moon run examples/hardware --frozen --target native -- --fan-identity-demo
```

The five standalone Fan accessors are `manufacturer()`, `model()`,
`part_number()`, `spare_part_number()` and `serial_number()`. Each preserves
the exact string, including leading zeros, and distinguishes an empty
string, explicit null and omission. The demo selects one fixture record and
takes no archive or URI arguments. The ordinary fan archive view continues
to display speed and power.

The bundled properties demo reads the same fan's assembly diameter in
millimeters and its affected device or region. This fan reports 80 mm and
`SystemBoard`. Its `replaceable()` flag is true under the vendor's independent
replacement policy, while its `hot_pluggable()` flag is false. Both accessors
return the reported boolean. `diameter_mm()` preserves zero and
`physical_context()` preserves unfamiliar text. All four distinguish explicit
null and omission.

```sh
moon run examples/hardware --frozen --target native -- --fan-properties-demo
```

## Follow advertised links / 跟随显式链接

| Client method / 方法 | Owner / 来源 | Result inside `Field` / 三态内结果 |
| --- | --- | --- |
| `processors(system)` | ComputerSystem.Processors | `Array[Processor]` |
| `memory(system)` | ComputerSystem.Memory | `Array[Memory]` |
| `thermal(chassis)` | Chassis.Thermal | `Thermal` |
| `power(chassis)` | Chassis.Power | `Power` |
| `sensors(chassis)` | Chassis.Sensors | `Array[Sensor]` |
| `leak_detectors(chassis)` | Chassis.LeakDetectors | `Array[LeakDetector]` |
| `thermal_subsystem(chassis)` | Chassis.ThermalSubsystem | `Resource` |
| `resource.thermal_subsystem()` | ThermalSubsystem.Status, CoolantConnectorRedundancy | `ThermalSubsystem` (local decode) |
| `thermal_metrics(subsystem)` | ThermalSubsystem.ThermalMetrics | `ThermalMetrics` |
| `leak_detection(subsystem)` | ThermalSubsystem.LeakDetection | `LeakDetection` |
| `environment_metrics(chassis)` | Chassis.EnvironmentMetrics | `EnvironmentMetrics` |
| `power_subsystem(chassis)` | Chassis.PowerSubsystem | `Resource` |
| `fans(subsystem)` | ThermalSubsystem.Fans | `Array[Fan]` |
| `filters(subsystem)` | ThermalSubsystem.Filters | `Array[Filter]` |
| `pumps(subsystem)` | ThermalSubsystem.Pumps | `Array[Pump]` |
| `heaters(subsystem)` | ThermalSubsystem.Heaters | `Array[Heater]` |
| `coolant_connectors(subsystem)` | ThermalSubsystem.CoolantConnectors | `Array[CoolantConnector]` |
| `power_supplies(subsystem)` | PowerSubsystem.PowerSupplies | `Array[PowerSupply]` |
| `batteries(subsystem)` | PowerSubsystem.Batteries | `Array[Battery]` |

An absent/null link returns Missing/Null without a request; a successful empty collection
returns Value([]). Unsafe links, malformed collections, 403, 404 and failed member reads
raise errors. There is no guessed path, automatic fallback, partial collection result,
permission bypass or retry. Legacy and modern resources may coexist; callers can choose
either or both explicitly. The library does not combine readings or double-count them.

链接缺失/null 时不发请求；成功的空集合返回 Value([])。危险链接、畸形集合、403、404
和成员读取失败均报错。不猜路径、不自动回退、不返回不完整集合、不绕过权限、不自动重试。
新旧资源可共存，由调用方明确选择；库不自动合并读数或重复计数。

Call `subsystem.power_subsystem_summary()` on the resource from
`power_subsystem(chassis)` for its reported power budget. `capacity_watts` is
allocatable capacity, `allocated_watts` is the current budget, and
`requested_watts` is the budget requested for future use. None represents
measured power draw, and the SDK does not derive remaining capacity or change
the budget. The subsystem's own health and health rollup stay separate.
Decoding this summary makes no additional read; missing and null fields are
kept distinct and malformed values are not coerced.

`subsystem.power_subsystem_summary()` 在本地读取子系统的可分配容量、当前预算与请求预算，
不将它们当作实际功耗。状态与汇总健康独立保留，不追加请求，不推算余量或改动分配。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-subsystem-budget)

To inventory a chassis with several power supplies, obtain its advertised subsystem
with `power_subsystem(chassis)`, then call `list_power_supplies(subsystem)`. Its
`items` retain readable supplies in service order across pages. Check `failures`
for the URI of each unreadable member. Each supply reports its own
`power_capacity_watts` (rated output in W) and `status`. Missing and null fields
retain their presence information. Reading this inventory requires no metrics GET.

按机箱盘点电源时，`list_power_supplies` 会在某个成员返回 404 后保留其他电源，
并记录失败 URI。每个电源的额定输出功率以瓦为单位，健康状态来自该电源的 `Status`。
[离线示例与固定版本对照](gofish/PUBLIC-EVIDENCE.md#modern-chassis-power-supply-inventory)

For fans in the same chassis, pass the resource from `thermal_subsystem(chassis)`
to `list_fans(subsystem)`. Read each fan's `speed_percent.reading` for the
reported percentage and `status.health` for its health. The paginated result
keeps readable fans in service order and identifies failed members by URI.
The strict `fans(subsystem)` method raises a member error.

同一机箱的风扇和电源可分别盘点。风扇的转速百分比和健康状态取自成员响应。
仓外示例展示了一台风扇读取失败时其余风扇和电源的结果。
[分页风扇清单的离线对照](gofish/PUBLIC-EVIDENCE.md#modern-chassis-fan-inventory)

Cooling filters are listed using `client.list_filters(subsystem)` on the
advertised thermal subsystem. Readable filters stay in service order across
pages, and failures identify the unreadable URIs. The strict
`client.filters(subsystem)` stops on a page or member failure. Reported
service hours, rated hours and differential liquid pressure (kPa) are
separate fields. The pressure excerpt source is not followed, and the
reader does not estimate remaining life or perform a servicing action.

冷却过滤器按散热子系统声明的集合读取。单个成员失败保留其他成员并记录 URI；额定时长、
实际使用时长和压差分别报告，不自动推算剩余寿命或访问压差传感器。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-filter-inventory)

Use `client.list_pumps(subsystem)` for the modern thermal subsystem's
declared pumps and any per-URI failures. `client.pumps(subsystem)` is strict.
Measured speed percentage and separately reported RPM are not interchangeable,
and neither is the configured setpoint. Inlet pressure remains in kPa.
The SDK does not follow sensor or control sources or set the pump's mode.

`list_pumps(subsystem)` 按声明读取冷却泵，保留跨页顺序和失败 URI。实测百分比、设备上报
的 RPM 与配置设定值不同，不转换、不跟读其来源，也不设置泵的工作模式。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-pump-inventory)

To inspect the bundled synthetic pump, run from the repository or unpacked package root:

```sh
moon run examples/hardware --frozen --target native -- --pump-asset-demo
```

The pump reports `00073` through `asset_tag()` and `Pump A` through
`user_label()`. Its own `location()` reports service label `P-00`, part
ordinal 0, and rack offset 0 in `EIA_310` units. The cooling unit has its
own tag and location. The demo reads only the selected pump. Empty strings,
explicit nulls and omitted fields remain distinguishable. The demo also shows the original
`production_date()` timestamp, the `hardware_version()` and `firmware_version`
independently, and the reported `location_indicator_active()` flag.
[DMTF Pump v1.2.0](https://redfish.dmtf.org/schemas/v1/Pump.v1_2_0.json)

Use `client.list_heaters(subsystem)` for the declared heaters. It keeps readable
models, part numbers, physical context and reported condition in service order,
with failures keyed by URI. `client.heaters(subsystem)` is strict, and
`client.get_heater(uri)` reads a known resource. A hot-plug flag is device
metadata, not a maintenance recommendation. An inventory read does not follow
the heater's related hardware, metrics, assembly or controls.

`list_heaters(subsystem)` 只读取散热子系统声明的加热器集合，保留顺序、件号和失败 URI。
热插拔标记保留原始状态，不作为操作建议。清单读取不隐式访问部件、指标或控制资源。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-heater-inventory)

Use `heater.metrics(client)` to read the explicitly advertised measurements
for one heater. Its exact seconds describe activity before power-on and during
runtime separately. The measured power (W), ordered temperature excerpts (°C)
and announced temperature count are reported as received. These readings are
not the `ThermalMetrics` subsystem totals. The SDK does not sum, follow excerpt
sources or reset any counters.

`heater.metrics(client)` 只读取单个加热器已声明的指标。关机时加热与运行时加热秒数
分别保留，和子系统汇总不相加；不跟读温度或功率传感器，也不重置计数。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#individual-heater-measurements)

Read the thermal subsystem's explicitly advertised leak-detection summary
with `client.leak_detection(subsystem)`. It reports group health, humidity
percentage, ordered detector excerpts and the service-reported detector count.
The summary health, group health and each reported detector state are not
inferred from one another. The reader does not follow excerpt sources or the
deprecated `LeakDetection.LeakDetectors` collection, and does not send alerts
or change reactions.

`leak_detection(subsystem)` 读取声明的漏液检测摘要，按原顺序保留分组与检测器报告。
摘要健康、分组健康和各检测器状态各自独立，不相互推断；不访问传感器来源、不修改反应
设置或发送告警。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-leak-detection-summary)

For modern standalone detector observations, use
`chassis.leak_detectors(client)`. It reads only the chassis's explicitly
advertised collection and returns URI-keyed failures. The strict client method
does not use the older thermal summary as a fallback. Detector state,
enablement and resource health remain distinct from group observations.
Electrical measurements are reported in A and V. `sensing_interval_reported`
keeps the value from `SensingFrequency` without assigning an unstated unit.
The read does not follow sensor sources or change reactions or enabled state.

`chassis.leak_detectors(client)` 只读机箱明确声明的独立检测器集合，不回退到已弃用的入口。
检测器状态、启用状态、健康和分组摘要分别报告；电流和电压保留原单位，采样间隔不猜单位。
不访问传感器来源、不改设置、不发送告警。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-leak-detector-inventory)

From the repository or unpacked package root, run the saved detector example:

```sh
moon run examples/hardware --frozen --target native -- --leak-detector-asset-demo
```

The selected detector reports `Drip tray A` through `user_label()`. Its own
`location()` reports service label `LD-00`, context `Detector rail`, part
ordinal 0 and rack offset 0 in `EIA_310` units.
The example also prints `warning_reaction_type()`, `critical_reaction_type()`
and `reaction_delay_seconds()` as stored settings. In this archive the
detector reports `OK` and separately names `None` for warning,
`GracefulShutdown` for critical, and a delay of zero seconds.

Use `client.list_coolant_connectors(subsystem)` to list declared connectors
and their failures. Flow (L/min), temperature difference (°C), pressure
difference (kPa), heat removed (kW) and measured valve position (%) are
separate reported values. The position is not the configured setpoint and
is not used to infer a valve action or state. The SDK leaves manager and
control links in the original response without requesting them or following
sensor excerpt URIs.

`list_coolant_connectors(subsystem)` 只读声明的接头及其测量值，保留失败 URI。流量、
温差、压差、移除热量和实测阀位分别保留。阀位不等于设定值，也不推断开关；不会访问管理
端点、控制资源或传感器来源。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-coolant-connectors)

`thermal.fan_redundancy()` and `power.power_supply_redundancy()` read embedded
groups from the respective subsystems. Match each group's `member_links` against
the source URIs and `failures` from one call to `list_fans` or `list_power_supplies`. A group can
declare a member for which neither result is available. Its membership is still
known. The group's own `status` supplies its reported health.

风扇组与电源组成员按声明顺序列出。用成员 URI 关联对应清单，一次 404 仍可保留组归属。
组健康取自组的 `Status`，读取组声明无需追加请求。
[风扇组对照](gofish/PUBLIC-EVIDENCE.md#declared-fan-redundancy-groups) · [电源组对照](gofish/PUBLIC-EVIDENCE.md#declared-power-supply-redundancy-groups)

`client.thermal_metrics(subsystem)` reads the explicitly advertised summary,
while `client.get_thermal_metrics(uri)` accepts a known metrics URI. A populated
inline resource with a valid Redfish link is used once; later calls read the link.
Missing and null declarations do not trigger a GET. The result distinguishes
intake, exhaust, ambient and internal temperatures in Celsius and retains the
temperature array in service order. Its reported count is separate from the
length of the array. Airflow (m³/min), differential pressure (kPa), subsystem
power (W), energy (kWh) and heater totals (s) are not converted or combined.
The excerpt source URI is metadata, not a network request.

`client.thermal_metrics(subsystem)` 只读取散热子系统显式声明的指标。首次可使用已展开的
资源，之后按原链接读取。进风、排风、环境和内部温度保留摄氏度；报告的温度条目数不由数组
长度推断。缺失、null 与零值分别保留，不自动读取 `DataSourceUri`，也不重置任何指标。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-subsystem-metrics)

Use `client.environment_metrics(chassis)` for the whole chassis, or
`client.get_environment_metrics(uri)` for a known metrics URI. This has the
same link and inline-read rules as the thermal metrics reader. Ambient and
device temperatures stay separate. Absolute humidity (g/m³), relative
humidity (%), device energy (J), energy (kWh), reported fan speeds (%) and
total power (W) retain their declared units and are not summed or converted.
Use `metrics.power_limit_set_point_watts()` to read the reported
`PowerLimitWatts.SetPoint` in watts. The offline example displays that value
alongside the selected record's `PowerWatts.Reading`. An omitted set point
displays as `missing`, an explicit null as `null`, and zero as `0`.

```sh
moon run examples/hardware --frozen --target native -- --environment-power-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack/Telemetry/environment
```

机箱级 `environment_metrics(chassis)` 与散热子系统指标分开读取。环境温度和设备温度
各自报告，绝对湿度与相对湿度不互换，焦耳和千瓦时不相加。风扇百分比保留声明顺序，
报告的条目数不由数组长度推断。可分别读取归档自报的功率限值与实测功率，保留零、null 和缺失。示例只读取所选记录。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-environment-metrics)

Processors, memory modules, drives and storage controllers each expose
`component.environment_metrics(client)` when they separately advertise it.
This does not use the component's specialized `Metrics` link, its chassis or
a sensor source as a fallback. A separately expanded environment resource has
its own one-time read state, independent of an expanded specialized resource.
Per-component power and temperature remain labeled with their own URI and are
not aggregated into a chassis reading.

处理器、内存、磁盘与存储控制器可分别读取自身声明的 `EnvironmentMetrics`。缺失时
不回退到专用指标、机箱或传感器；已展开的环境与专用指标各自只使用一次。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#per-component-environment-metrics)

Use `sensor.location()` and `manager.location()` to read the service label and
part location context from the saved resource. A sensor can have a physical
context, related items or a log entry that refers to it and still omit
`Location`. A manager can likewise declare its containing chassis and omit
its own service location.

`sensor.location()` 和 `manager.location()` 仅读取各自声明的维修位置。
即使日志指向该传感器，或管理器所在的机箱有标签，缺失的位置也保留为缺失。
[合成用例与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-sensor-and-manager-locations)

Use `chassis.location()` and `adapter.location()` for the service labels and
part location contexts reported on each resource. After listing adapters with
`chassis.network_adapters(client)`, the two location accessors read the saved
records directly. A labelled chassis or a `Controllers[].Location` entry in the adapter's JSON
leaves a missing adapter location unchanged.

`chassis.location()` 与 `adapter.location()` 分别读取机箱和网卡自身声明的维修位置。
网卡缺失位置时，即使机箱或网卡内嵌控制器有标签，结果也保留为缺失。
[合成用例与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-chassis-and-network-adapter-locations)

Use `--chassis-parts-demo` to inspect the bundled synthetic chassis:

```sh
moon run examples/hardware --frozen --target native -- --chassis-parts-demo
```

`sku()` reads the stock-keeping unit, `part_number` the installed part number,
and `spare_part_number()` the spare part number. `hardware_version()` reads
the vendor's `Chassis.Version` text. Chassis v1.28.0 has no top-level
`FirmwareVersion` property.
The same demo shows the vendor-policy independent replacement flag (`replaceable()`),
the hot-plug capability (`hot_pluggable()`), and readiness at capture time
(`ready_to_remove()`). The sled explicitly reports `true`, `true` and `false`,
respectively. Each flag comes directly from the selected chassis record.

The demo also prints `electrical_source_names()` and `heating_cooling_equipment_names()`
from the same chassis. Each is an ordered list of descriptive labels for external
equipment. Duplicate labels, surrounding spaces, empty strings and null slots keep
their positions. The SDK also distinguishes an omitted array, a captured null and
an empty list. Reading the labels requires only the saved chassis record.

The sled also reports `Links.Drives@odata.count` as 7 alongside one legacy
drive link. `chassis.linked_drives_count()` reads this saved annotation as
`Field[Int64]`; it needs only the chassis record. An explicit zero, a JSON null,
and an omitted count remain distinct.

The chassis demo prints the reported `LocationIndicatorActive` boolean and
the legacy `IndicatorLED` string on separate lines. Use
`chassis.location_indicator_active()` and `chassis.indicator_led()` to read
them independently, including unknown LED text and explicit nulls. The
`--fan-properties-demo` reads the selected standalone fan's own
`location_indicator_active()`.

For a saved Supermicro chassis, `supermicro_identifiers()` reads `BoardID`,
`BoardSerialNumber` and `GUID` from `Oem.Supermicro`. It preserves the spelling
of each string, including leading zeros and GUID letter case. The standard
chassis serial number and UUID remain available separately. This demo uses a
built-in synthetic record and takes no archive argument:

```sh
moon run examples/hardware --frozen --target native -- --supermicro-chassis-demo
```

`ChassisInfo::power_profile()` reads the reported lower and upper bounds on total
chassis power consumption in watts. `powered_by_parent` records whether the
containing chassis supplies power. A reported `false` leaves the individual
power source unspecified. The synthetic sled reports 0 W, 312.75 W and `false`.
To read these specifications from the archive:

```sh
moon run examples/hardware --frozen --target native -- --chassis-power-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/sled-demo
```

`ChassisInfo::dimensions()` reads the selected chassis's published height, width
and depth in millimetres, mass in kilograms, and separately reported rack height.
The rack height uses the chassis's `RackUnits` convention and can be fractional.
Run the example from the repository or unpacked package root:

```sh
moon run examples/hardware --frozen --target native -- --chassis-dimensions-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/sled-demo
```

Select `/redfish/v1/Chassis/rack` in the same command to display the rack's
mounting specifications. `ChassisInfo::rack_mount()` reads its reported
capacity (42.5 rack units), usable depth (884.5 mm), width convention
(`EIA_310_Telco`) and rack-unit convention (`EIA_310`). The enclosure itself
is 1100 mm deep. `RackMountCapacityUnits` is defined for `ChassisType: Rack`.

Use `dimm.location()` or `processor.location()` to read the component's reported
`Location.PartLocation.ServiceLabel` and `Location.PartLocationContext`. Read
`dimm.device_locator` or `processor.socket` separately when you need the
locator or socket designation. A DIMM can report a topology slot under
`MemoryLocation` and still omit its service location.

`dimm.location()` 和 `processor.location()` 读取部件自己声明的维修标签与位置上下文。
即使有内存条定位器、拓扑槽号或处理器插座，维修位置仍可能缺失。
[合成清单与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-dimm-and-processor-locations)

Use `dimm.rank_count()`, `dimm.data_width_bits()` and `dimm.bus_width_bits()`
for the DIMM's reported rank count and widths in bits. Read each field
independently. A reported bus width can accompany an unreported data width.
[DIMM rank and width comparison](gofish/PUBLIC-EVIDENCE.md#dimm-rank-count-and-widths)

Call `dimm.memory_location()` for the socket, memory controller, channel and slot
numbers declared in `MemoryLocation`. Each is a separate optional integer.
Controller 0 is a reported coordinate. A DIMM with only a service label has no
reported coordinates. [DIMM coordinate comparison](gofish/PUBLIC-EVIDENCE.md#dimm-connection-coordinates)

Use `supply.location()` or `fan.location()` to read a service label
(`Location.PartLocation.ServiceLabel`) and its `PartLocationContext` from the
component itself. This works for standalone resources and legacy members of
`Power.PowerSupplies` and `Thermal.Fans`. An absent supply can still report
the label of its bay. An unlabelled component keeps its own missing values.

`supply.location()` 和 `fan.location()` 可读取独立资源及旧版内嵌成员自身报告的维修标签与位置上下文。
状态为 `Absent` 的电源仍可报告槽位标签；缺失字段保留缺失状态，机箱标签不参与填充。
[合成清单与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-power-supply-and-fan-locations)

For measurements of an individual supply from `list_power_supplies`, call
`supply.metrics(client)`. Legacy embedded supplies and modern supplies without
a declared metrics link cause no extra request. `client.get_power_supply_metrics(uri)`
reads a known metrics URI directly. Input and output power (W) remain distinct
from the supply's rated capacity and the chassis's total power. The metrics
resource has its own status. Fan and rail arrays retain service order, and each
reported count is independent of the array length. The single fan reading and
fan array are not combined. `metrics.polyphase_current_amps()` returns the named input
conductors. `metrics.polyphase_voltage_volts()`, `metrics.polyphase_power_watts()`
and `metrics.polyphase_energy_kwh()` return the named conductor pairs for volts,
watts and consumed kilowatt-hours respectively. Each excerpt retains its reading
and its declared sensor URI. The archive reader displays the URI without fetching it.

The same `phases` example shows two optional details on their declared excerpts:

| Saved source | SDK on `PowerSupplyMetrics` | Reported detail |
| --- | --- | --- |
| `InputPowerWatts`, `OutputPowerWatts` | `input_power_excerpt()`, `output_power_excerpt()` | `apparent_va` in VA |
| `RailPowerWatts` | `output_rail_power_excerpts()` | `apparent_va` at each original rail index |
| `PolyPhasePowerWatts` | `input_phase_power_excerpts()` | `apparent_va` for the named input pair |
| `EnergykWh`, `PolyPhaseEnergykWh` | `total_energy_excerpt()`, `input_phase_energy_excerpts()` | `lifetime_kwh` for the supply or named input pair |

Each typed excerpt also exposes `sensor.reading` and `sensor.data_source_uri()`. For energy, `Reading` reports the current accumulation period and `LifetimeReading` reports the sensor lifetime. The example reads both from the saved record.

`supply.metrics(client)` 读取现代电源单元显式声明的指标，传统内嵌电源不会额外发起请求。
额定功率、实测输入/输出功率、整机功率分别保留，指标的健康状态不覆盖电源本身的健康状态。
风扇与输出电源轨按响应顺序列出，计数不由数组长度推断。输入多相电流按导体、电压、功率和累计能耗按导体对分别读取，保留各自的单位、零值、显式 null 和未报告状态。功率摘录分列实功率（W）与视在功率（VA），能耗摘录分列本周期与传感器生命周期累计值（kWh）。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-supply-measurements)

Follow the power subsystem's advertised `Batteries` collection with
`client.list_batteries(subsystem)`. Readable members stay in service order
across pages; an unreadable member appears by URI in `failures`.
`client.batteries(subsystem)` is strict, and `client.get_battery(uri)` reads a
known member. Charge state (for example, Charging) is not charge percentage.
Reported actual and rated capacities are separate in Ah and Wh. The sensor
excerpt for state of health is not a live sensor read.

`list_batteries(subsystem)` 只跟随明确声明的电池集合，保留跨页顺序与失败 URI。
实际容量与额定容量分别保留 Ah 和 Wh；充电状态不能推导充电百分比。健康百分比来自
成员响应，不自动请求传感器或执行自检、校准、重置。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-battery-inventory)

Read a saved battery's `manufacturer()`, `model()`, `part_number()`,
`spare_part_number()` and `serial_number()` to get its own reported strings.
The getters preserve leading zeros, whitespace, empty strings, nulls and
omissions. The hardware example displays these fields only in its built-in
synthetic battery demo:

```sh
moon run examples/hardware --frozen --target native -- --battery-identity-demo
```

The same demo shows `production_date()` (manufacture) and `serviced_date()`
(entry into active service). Both return the recorded text, including fractional
seconds and the UTC offset. `hardware_version()` reads `Version` and
`firmware_version()` reads `FirmwareVersion`. Each getter reports its own
property's presence independently.

In the synthetic demo, `battery.location()` reads the service label, part
context, ordinal and rack placement from the selected battery. Its
`location_indicator_active()`, `hot_pluggable()` and `replaceable()` values
describe the captured indicator state and two separately reported capabilities.
Each preserves an omitted flag, explicit null, and explicit false.

Use `battery.protected_memory_links()` and
`battery.protected_storage_controller_links()` to inspect the declared components
backed by a battery during power loss. These methods read the `Links` object
locally and preserve declaration order. The snapshot example correlates exact URIs
with the existing memory/controller inventory; a declared resource outside that
inventory is not assumed unprotected or unavailable. Missing declarations do
not prove chassis-wide protection. If a caller explicitly wants to read the
components, `battery.protected_memory(client)` and
`battery.protected_storage_controllers(client)` report readable items and
failures keyed by URI.

电池的 `Links.Memory` 和 `Links.StorageControllers` 声明断电时受保护的部件。
示例只按完整 URI 关联已有快照，不额外读取、也不把未观察到的部件判为不可用。声明缺失不
证明供电覆盖整个机箱；需要读取部件时可显式调用两个类型化入口，并逐 URI 查看失败。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#battery-protected-components)

To see which batteries a saved storage controller declares supply it, select its exact key in the [synthetic controller archive](../tools/fixtures/controller-inventory.json).

```sh
moon run examples/hardware --frozen --target native -- --controller-batteries-archive \
  tools/fixtures/controller-inventory.json /redfish/v1/Storage/array/Controllers/A
```

`controller.battery_links()` reads the controller's own `Links.Batteries` in declaration order. The example shows B2 (`Idle`), the uncaptured key, then B1 (`Charging`). It displays charge state only for a saved body explicitly typed as `Battery`. The neighboring battery reports a reverse controller link and is absent from this output. Missing, null and empty declarations have distinct output. DMTF excludes batteries supplying power at chassis level from this property. Lenovo's example illustrates the separate battery-to-controller direction. [DMTF StorageController v1.6.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_6_0.json) · [Lenovo XCC3 Battery properties](https://pubs.lenovo.com/xcc3-restapi/battery_properties_get)

控制器示例只查看它在归档中声明的电池键，按原顺序保留未采集项。相同机箱和电池上的反向声明都不能补出控制器的声明。

Use `battery.metrics(client)` to read the battery's advertised measurements.
The charge percentage, stored charge (Ah) and stored energy (Wh) are declared
measurements, not inferred from rated or actual capacity. C-rate, E-rate and
discharge cycles are read as reported. Keep cell and output voltages, input and
output currents, and their array counts separate. Known metrics URIs can be
read directly with `client.get_battery_metrics(uri)`; neither read fetches
sensor excerpt sources.

`battery.metrics(client)` 按声明读取电池测量值，不用已存电量或额定容量反推充电百分比。
电池单体电压、输入/输出电压与电流分开读取，保留数组顺序和服务端计数。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#battery-measurements)

For a physical drive from a storage, volume or PCIe inventory,
Drive `encryption_ability()` and `encryption_status()` expose
separate reported names. Support for encryption does not infer a locked
or unlocked state; legacy spellings and unrecognized names are preserved.
These observations do not read keys or protected contents or perform
unlocking, erasure, or encryption changes.

物理盘的加密能力与状态分开读取，保留旧拼法与未识别名称。支持加密不等于已锁定或解锁；
不访问密钥或盘内容，不解锁、擦除或更改加密。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-drive-encryption-metadata)

`drive.hot_spare_type()` and `drive.status_indicator()` report
separate drive observations. They do not attach the drive to a volume
or pool's declared spare role, replace its health status, or control
an LED. The inventory keeps the existing explicit member and spare
relationships separate from these values.

盘自己的热备类型与状态指示分别按原报告读取，不替代卷、池的显式热备关联或健康状态，
不控制指示灯。快照将原有成员/热备拓扑与盘自报值分开。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-drive-spare-type-and-indicator)

`drive.operation_observations()` lists only the drive's already
reported operation rows. The modern type, deprecated name and
unsigned integer progress are independent observations; a reported
value is not clamped or used as a task state. No task is fetched,
started, cancelled or polled.

物理盘的操作列表只观察已有报告，分别保留现代类型、旧名字和无符号进度原值。
不夹断原值、不推断任务状态，不查询、启动、取消或轮询任务。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-drive-operation-observations)

`drive.metrics(client)` follows the drive's explicit `Metrics` link.
`client.get_drive_metrics(uri)` reads a known metrics URI directly.
The cumulative read and write counters are kibibytes, not transfer rates.
Error counts and byte counters use exact signed 64-bit integers; a zero counter
is not a null or missing counter. Elapsed power-on hours may be fractional.
`NVMeSMART` can be decoded separately as described below. The snapshot example reads metrics
once per drive URI even when inventory also finds it through a RAID volume.

`drive.metrics(client)` 仅跟随物理盘声明的指标链接。累计读写量以 KiB 表示，不等于传输速率。
计数保留精确的 64 位整数，区分零、null 和缺失。示例按完整盘 URI 去重，不重复读取同一块盘的指标。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#physical-drive-counters)

A modern storage controller reports separate lists from
`supported_controller_protocols()`, `supported_device_protocols()`
and `supported_raid_types()`. They are declarations, not the
active protocol or current array layout. Order, unknown names and
nullable RAID entries are preserved. This does not inspect devices
or a legacy embedded controller to fill missing values.

现代存储控制器的管理通信协议、连接设备协议、支持的 RAID 类型分别读取；不将能力当作实际配置，
不访问设备或借旧内嵌控制器补值。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-controller-protocols-and-raid-capabilities)

`controller.cache_summary()` reads the inline total and persistent
cache sizes in MiB and the cache's own health. It does not calculate a
size, assume persistence, replace the controller's health, or change
caching. Missing, null and reported zero remain separate.

控制器缓存总量、持久部分（MiB）及缓存健康各取报告，不推算、不替代控制器健康、不修改策略；
未报告、null 和零分别保留。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-controller-cache-summary)

`controller.controller_rates()` reports the controller's configured
resource-share percentages for consistency checks, rebuilds and
transformations. These values are not operation progress, measured
bandwidth or proof that work is currently running. The read does
not change settings or run any of those operations.

控制器报告的一致性检查、重建、转换资源比例分别读取，不当作任务进度、实测吞吐或正在运行的证据；
不改设置、不触发操作。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-controller-resource-rates)

`controller.nvme_queue_info()` reports the inline NVMe controller
type and version, allocated submission and completion queues and the
raw zero-based maximum queue size. Queue counts and the index are
separate. The accessor does not identify transport discovery endpoints,
enumerate attachments, compute throughput or send commands.

控制器 NVMe 类型、版本、已分配的提交/完成队列和零基最大队列尺寸分别显示原值；
不探测发现地址、不枚举挂接设备、不计算吞吐或下发命令。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-controller-nvme-queues)

`controller.nvme_max_attached_namespaces()` exposes a limit,
not the number of namespaces currently attached.
`nvme_placement_capabilities()` separately reports the ability to
report namespace granularity and support for NVM sets and endurance
groups. Neither accessor derives topology, attaches a namespace or
queries one of the supported resource groups.

控制器最大附接命名空间数是上限，不是当前数量。粒度报告、NVM 集合和耐久组支持能力独立读取；
不推导拓扑，不访问或挂接资源。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-controller-nvme-placement-capabilities)

`controller.nvme_ana_observations()` gives the selected controller's
reported Asymmetric Namespace Access rows. A row retains the reported
state and declared volume URI without visiting the target. Same-URI
rows, ordered null entries and unknown state names are not merged
or resolved into an effective availability decision.

控制器 ANA 行保留原状态和声明卷地址，不访问卷；同地址、null 行与未识别状态原样保留，
不合并或推断实际可用性。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-controller-nvme-ana-observations)

On a saved Volume, `volume_usage()` returns the reported usage text and
`is_boot_capable()` reports whether the volume contains a bootable image.
`logical_unit_number()` reads the volume's own host-visible integer LUN.
Swordfish Volume v1.10.2 defines this property for a single connection without
a StorageGroup configuration. Each accessor preserves omission and explicit
null, including the distinction between an omitted LUN and LUN zero.
The same saved volume exposes its reported use of compression through
`compressed()` and deduplication through `deduplicated()`. Each flag retains
explicit false, null, and omission. `provisioning_policy()` preserves the
reported allocation policy text, including unfamiliar values.
For hierarchical RAID, `media_span_count()` reports media elements per span
of the secondary RAID. `connections_count()` reads the top-level
`Connections@odata.count` annotation even when the saved `Connections`
array is incomplete. `recoverable_capacity_source_count()` reads the
top-level integer property `RecoverableCapacitySourceCount`, the reported
number of sources available to replace a failed equivalent source. These
three reads preserve zero, null and omission. Read the original JSON integer
tokens with `preserve_number_repr=true` for counts above the safe Double range.

Read the volume's own display name, manufacturer or implementer, and
implementation model with `display_name()`, `manufacturer()`, and `model()`.
These accessors preserve the reported text, including whitespace and leading
zeros, and distinguish empty strings, explicit null, and omitted fields.
The resource name remains available through `volume.resource.name`.

`access_capabilities()` reads the volume's advertised storage access capabilities
in order, preserving duplicates, unfamiliar names and null entries. A declared
empty list, explicit null and omission stay distinct. Caller authorization is
a separate service decision. `io_perf_mode_enabled()` reads the volume's own
I/O performance mode flag and distinguishes explicit false, null and omission.

Run the built-in synthetic volume example with:

```sh
moon run examples/hardware --frozen --target native -- --volume-usage-demo
```

Call `storage.storage_groups(client)` to read the logical units mapped by each
storage group. Each group has its own resource ID, name and ordered `mapped_volumes`
rows. A row pairs the reported SCSI `logical_unit_number` with its declared
`volume_uri`. The same volume can have a different LUN in another group.
Inspect `result.failures` alongside the readable groups. Reading the mappings
performs no volume GET.

Read `group.status` for the storage group's own `health`, `health_rollup` and
operating `state`. The service supplies the rollup. When a child omits its
status, its field stays missing even if its parent reports a value.

`StorageGroup.status` 保留存储组报告的健康、汇总健康和运行状态。盘点卷或父组时，
每个资源保留自己的读数。[保存清单与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-group-status)

On a group that declares the legacy top-level `Volumes` array,
`group.volume_uris()` inspects that list and `group.volumes(client)` reads its
members. Check both `items` and `failures`. The group can declare volumes with
no reported LUN, and a mapped volume can be absent from this list.

旧存储组可通过 `group.volumes(client)` 按声明顺序盘点卷。只查看声明时，
`volume_uris()` 可区分字段缺失、null 和空数组。没有声明列表时不会查询 LUN 映射的目标。
[同一归档的两种卷关系](gofish/PUBLIC-EVIDENCE.md#declared-storage-group-volumes)

Use `group.child_storage_groups(client)` to list a group's immediate subgroups,
or `group.parent_storage_groups(client)` to see where it belongs. Each reads
one direction from the group's own `Links`. Check `items` for groups in the
declared order and `failures` for individual URIs that could not be read.

盘点存储组层级时，`child_storage_groups(client)` 读取直接子组，
`parent_storage_groups(client)` 读取直接父组。两者都只走一跳，按各自声明的顺序
返回可读组，并单列失败 URI。成员未声明反向关系时，SDK 不会从另一组推断。
[存储组层级对照](gofish/PUBLIC-EVIDENCE.md#declared-storage-group-hierarchy)

Use `group.client_endpoint_groups(client)` and `group.server_endpoint_groups(client)`
to inventory the endpoint groups declared on each side of a storage group. Each call
reads its own top-level array in order and reports failures by URI. The returned
`EndpointGroup.group_type` comes from the member record and can be missing on
either side. Reading the groups stops before their member endpoints.

存储组的客户端和服务端端点组分别按各自的顶层数组读取。可读组和失败 URI 同时返回；
组自身未报告角色时保留缺失状态。缺失、null 或空数组均不触发成员读取。
[两侧声明与逐项失败对照](gofish/PUBLIC-EVIDENCE.md#storage-group-client-and-server-endpoint-groups)

Inspect `group.class_of_service_uri()` for the group's own `Links.ClassOfService`
declaration. `group.class_of_service(client)` reads that class's identity and
version in one hop. Missing and null declarations remain distinct. A failed
read of a declared URI returns its error.

存储组可通过 `class_of_service(client)` 读取自己声明的服务级别。
未声明或显式为 null 时不会发起读取，也不会用成员卷的级别或存储服务的默认级别填充。
[合成归档与复现命令](gofish/PUBLIC-EVIDENCE.md#declared-storage-group-class-of-service)

The pool inventory describes capacity and allocations. The subsystem volume
collection lists volumes. The storage group supplies the LUN mapping in its own
scope. GoFish v0.27.0 records `Storage.StorageGroups` as introduced in Storage
v1.8 and deprecated in v1.15 in favor of `Connections`. This reader follows
the declared `StorageGroups` URI on systems that report it.

用 `storage.storage_groups(client)` 可按组读取 LUN 与卷 URI 的对应关系。
同一卷在不同组里可以有不同 LUN。单项错误按 URI 返回，可读组保持声明顺序。
[固定版本对照与合成归档](gofish/PUBLIC-EVIDENCE.md#storage-group-volume-mappings)

To list the drives of a chassis without a system or storage subsystem, call
`chassis.drives(client)` on its `ChassisInfo`. It reads the declared `Drives`
collection across pages and uses legacy `Links.Drives` only when the collection
has no URI. Check both `items` and `failures` to keep readable drives in
declaration order and identify unavailable members by URI.

仅有机箱资源时，可调用 `chassis.drives(client)` 读取磁盘。现代集合已声明 URI 时，
即使集合为空或读取失败也不会再读旧列表。两种声明都没有提供地址时，返回空数组。
[合成夹具与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-drive-discovery)

Call `storage.controllers(client)` to list the modern controller collection declared
by a storage subsystem. This works on shelves without volumes. Readable controllers
retain their advertised order, and each failed member has its own URI in `failures`.
Volume associations remain available separately through `volume.controllers(client)`.
For the legacy `StorageControllers` array, call `storage.embedded_controllers()` on
an already-read Storage. Each row exposes its local `member_id`, `model` and
`firmware_version` as reported strings. The accessor preserves array order, null
slots and the distinction between a missing, null or empty array. It performs no GET.

通过 `storage.controllers(client)` 可读取存储子系统声明的控制器集合。无卷的磁盘柜也可盘点；
可读控制器按声明顺序保留，单项错误按 URI 返回。
旧数组用 `storage.embedded_controllers()` 就地读取，保留行顺序、局部 `MemberId`、型号和固件原文。

A saved storage subsystem exposes its top-level `Identifiers` through
`storage.identifiers()`. It uses the existing `VolumeIdentifier` view of the
standard `Resource.Identifier` row. Each row contains only `DurableName` and
`DurableNameFormat`. The array retains order, duplicates and null rows. The
list and its fields distinguish omission and explicit null, and a reported
empty list stays empty. Configuration and encryption identifiers are outside
this view. Run the built-in synthetic example with:

```sh
moon run examples/hardware --frozen --target native -- --storage-identifiers-demo
```

On a saved Storage resource, `drives_count()`, `redundancy_count()`, and
`embedded_controllers_count()` read the top-level `Drives@odata.count`,
`Redundancy@odata.count`, and legacy `StorageControllers@odata.count`
annotations. Each returns `Field[Int64]`. An explicit zero, null and omission
stay distinct. Only the selected Storage record is needed.

The same saved-archive example reads four separate annotations on a
`StorageService`: `LinesOfService@odata.count`, `StorageSubsystems@odata.count`,
`SpareResourceSets@odata.count`, and `Redundancy@odata.count`. Use
`lines_of_service_count()`, `storage_subsystems_count()`,
`spare_resource_sets_count()`, and `redundancy_count()` on the selected service.
Each reads an exact integer from the root of that record. A service can
list members and omit the corresponding count, and a reported redundancy
count gives no assessment of their health.

On the same service, `identifier()` reads the single inline `Identifier`
object's `DurableName` and `DurableNameFormat`. The synchronous
`line_of_service_collection_uris()` accessor reads each `LinesOfService`
row's declared `@odata.id` with the SDK's existing link validation. It
preserves order and repetitions and distinguishes an omitted, null or empty
array. The targets need not be present in the saved archive. The demo
prints these links alongside the service's separately reported count.

```sh
moon run examples/hardware --frozen --target native -- --storage-counts-demo
```

Read a standalone controller's reported manufacturer, installed part number,
SKU, serial number and inventory tag with `manufacturer()`, `part_number()`,
`sku()`, `serial_number()` and `asset_tag()`. Each accessor reads one string
from the selected StorageController record and preserves whitespace, leading
zeros, empty strings, null and omission. The same record exposes its logical
controller flag through `is_logical()` and the maximum speed of the bus to
its storage devices in Gbit/s through `speed_gbps()`. On the host side,
`pcie_interface()` returns the shared `PCIeInterface` view with negotiated
and maximum generations and lane counts. Each accessor preserves omission
and explicit null. To display the built-in synthetic controller, run:

```sh
moon run examples/hardware --frozen --target native -- --controller-identity-demo
```

On an individual controller, `controller.identifiers()` returns its ordered
durable names and formats. `controller.location()` reads two fields from its
own `Location`: `PartLocation.ServiceLabel` and `PartLocationContext`.
Use the label to identify a service bay and the context to distinguish a bay
in one drawer from a similarly labelled bay in another. Each field retains
missing, null and empty text. Other location fields remain in the resource JSON.
[控制器自身标识、位置与合成对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-controller-identifiers-and-location)

Use `controller.metrics(client)` on a controller from `volume.controllers(client)`
to follow that controller's advertised metrics resource. ECC and parity counts
describe controller memory, not attached drive media. State-change count is
the reported number of changes and does not replace the controller's current
`Status.State`. Counters keep exact signed 64-bit values and distinguish
missing, null and zero. Embedded NVMe SMART data remains available without
another request. These reads do not reset counters.

`controller.metrics(client)` 仅跟随控制器明确声明的链接。ECC、奇偶校验计数属于控制器
内存，不与磁盘介质错误合并；状态切换次数也不替代当前状态。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#storage-controller-counters)

Call `metrics.nvme_smart()` on a drive or controller metrics result to decode
its optional embedded `NVMeSMART` object locally. Its counters use exact signed
64-bit integers. NVMe data units are not raw bytes and are not converted.
The sensor array retains order and null slots. Device-critical flags and
endurance-group flags stay separate. Reported `PercentageUsed` can exceed
100%; it is a wear estimate, not proof of failure. A malformed SMART field
raises only when decoding SMART, so it does not discard generic counters.

磁盘和控制器的 `metrics.nvme_smart()` 只解析各自已获取的数据，不再次发请求。
保留精确整数、温度数组的 null 占位，以及设备和耐久组各自的告警。已用寿命百分比可超过
100%，不以此单独判定故障，也不把 NVMe 数据单元当作原始字节。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#embedded-nvme-smart)

Call `chassis.assembly(client)` on a chassis from the inventory to obtain its
explicit assembly catalog, or use `client.get_assembly(uri)` for a known
Assembly URI. Ordered embedded records show reported model, part and spare
numbers, SKU, vendor and condition. The announced count is separate from the
records actually returned; no per-part request is made. A `BinaryDataURI` is
only metadata. No binary image is fetched or replaced, no location indicator
is changed, and the example avoids printing serial numbers or image URIs.
Location and other unsupported member fields are preserved in the member JSON.

`chassis.assembly(client)` 读取机箱已声明的部件清单。型号、件号、备件号、SKU 等按
服务端顺序保留，报告总数不由数组长度推断。二进制数据 URI 只保留为元数据，不下载或写入。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-assembly-parts)

When matching part records, use the pair `(catalog URI, MemberId)`: member IDs
are local to their catalog. The same ID can appear under another component.
Do not infer an ID if one is absent. `replaceable` and `ready_to_remove` report
independent flags; missing, null and explicit false remain separate. Neither
flag is an instruction or a decision to remove hardware.

部件身份用「清单 URI + MemberId」区分；不同清单都可有编号 0。可更换标记和
可移除就绪标记独立保留，缺失和 null 不当作 false。它们只是设备报告的元数据。
[字段与作用域对照](gofish/PUBLIC-EVIDENCE.md#assembly-member-identity-and-reported-flags)

Processors, memory modules, drives and storage controllers also expose
`component.assembly(client)` for their own declared catalog. A missing
component catalog does not fall back to the chassis catalog. The example
keeps reported part identifiers grouped by the exact catalog URI and reads
no binary image.

处理器、DIMM、磁盘或存储控制器可分别读取自己明确声明的部件清单。不用机箱清单推断单个
部件的件号，也不跟读声明的二进制 URI。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#compute-and-storage-assembly-catalogs)

Modern standalone fans and power supplies, and battery resources, expose
`assembly(client)` for their own declared part catalog. Legacy embedded
fans and supplies without a separate resource return Missing without a
request. The SDK does not emulate the separate GoFish legacy ThermalFan
assembly path. Reported part data does not operate a location indicator or
make a claim about whether it is safe to remove hardware.

独立的现代风扇、电源及电池可读取自身声明的部件清单。传统内嵌风扇、电源没有独立资源时
返回 Missing，不推断目录、不访问二进制图片，也不控制定位灯或建议拆卸。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-and-cooling-assembly-catalogs)

Physical network adapters and PCIe devices may advertise their own assembly
catalog. `adapter.assembly(client)` and `device.assembly(client)` follow only
that explicit link. These part records do not come from the associated
Ethernet interfaces or PCIe functions.

物理网卡和 PCIe 设备的 `assembly(client)` 按自身声明读取部件清单，不以逻辑接口或
PCIe Function 的记录替代。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#network-and-pcie-assembly-catalogs)

`client.telemetry_service(root)` reads only an advertised TelemetryService
summary. A reported `false` or zero is not an unknown value. The minimum
collection interval retains the reported duration string; it is not the
current sampling schedule. Report and report-definition URIs are displayed
as declarations, without reading a collection, creating a report, changing
sampling or subscribing to events.

`client.telemetry_service(root)` 只读服务根明确声明的遥测服务摘要。保留关闭、零、空值和
未上报的区别；最小采集间隔不是当前采样频率。只显示报表与报表定义的声明 URI，不读取清单、
生成报表、修改采样或订阅事件。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#service-root-telemetry-summary)

Use `telemetry.metric_report_entries(client)` separately to list the declared
report collection and its continuation pages. Data already inlined by the
service is decoded locally; a link-only entry is not a report read. The SDK
does not request expansion or fetch report members because a member GET can
generate a report for an `OnRequest` definition. Use `Resource::metric_report`
to decode data already available in a saved snapshot. Sample and report
timestamps stay independent, repeated samples stay ordered, and exact text,
JSON null and missing values remain distinct. Definitions and source pointers
are metadata only.

`telemetry.metric_report_entries(client)` 仅请求报表清单及续页，解析服务已内联的内容。
`OnRequest` 报表单项 GET 可能触发生成，因此只列链接，不访问成员，不请求展开。已保存报表可本地
解析，保留报表和样本各自的时间、重复样本、原始文本、JSON 空值和未上报。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#inline-telemetry-metric-reports)

`telemetry.metric_report_definitions(client)` inventories existing definitions
and their reported mode, enablement, selected schedule settings, status and
report link. It never expands a definition's linked report, even when the
client has collection expansion defaults. For an already-available report,
`report.metric_report_definition(client)` may explicitly read its definition.
`OnRequest`, a vendor mode, or a missing rule is displayed as reported. No
setting, schedule, report member, trigger or source property is changed or run.

报表定义按声明清单读取，保留模式、启停、计划和报表链接。即使客户端默认配置展开，也不展开
报表。已获得的报表可另行读取其声明的定义；不跟随定义指回的报表，不执行计划、规则或采集。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#telemetry-metric-report-definition-metadata)

`telemetry.metric_definitions(client)` separately inventories the declared
metric definitions. Their metric kind, data type, implementation, case-sensitive
unit text, linearity, precision, physical context and sensing interval are
metadata. The reader does not infer a definition URI from a sample's metric
ID, expand property selectors, convert values, evaluate a calculation or fetch
a referenced operand. Unknown enum strings stay verbatim.

遥测指标定义按服务声明单独读取。类型、数据类型、实现方式、单位大小写、线性标记、精度和采样
信息按原样保留，不由样本 ID 猜测定义地址，也不解析属性模板、执行公式、访问计算输入或转换数值。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#telemetry-metric-definition-metadata)

For older samples that explicitly declare `MetricValue.MetricDefinition`,
`sample.metric_definition_link()` exposes the original URI without a request.
Call `sample.metric_definition(client)` to explicitly read only that definition.
The deprecated link, the sample's `MetricId` and its property pointer remain
separate; a missing or null link never falls back to another field.

旧格式样本仍可查看和显式读取声明的 `MetricDefinition` 链接。该链接、`MetricId` 和属性
指针不互相代替，缺失或空值时不访问任何地址。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#legacy-metric-value-definition-links)

`client.event_service(root)` reads the advertised event-service capabilities:
reported format names, registry prefixes, resource types, retry settings and
status. The SSE endpoint is a declared address only. An absent format list is
not filled in by the inventory reader. No event stream is opened, no target
is contacted, and no subscriptions or test events are read or changed.

`client.event_service(root)` 只读服务根声明的事件能力、重试设置和状态。SSE 地址仅显示，
不建立连接、不访问目标，不读取或改动订阅，也不发送测试事件。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#service-root-event-capabilities)

`client.job_service(root)` reads the advertised job service's own time text,
enablement, health and document validation policy. It does not substitute a
TaskService summary or infer system time. The Jobs collection URI is metadata;
this read does not inspect jobs, validate documents, submit or cancel work,
or contact an executor.

`client.job_service(root)` 读取 JobService 自身报告的时间、启停、健康和文档验证策略，
不当作系统时钟或 TaskService。只显示 Jobs URI，不读取、提交、验证、执行或取消作业。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#service-root-job-summary)

`job_service.jobs(client)` reads existing jobs only from the explicitly
advertised collection. The selected view reports identity, separate state and
health, progress, and raw start/end timestamps. Zero, null and unreported
progress remain distinct, and progress does not imply a completion state.
Redfish specifies 0–100; inventory does not clamp an out-of-range device
report or substitute for schema validation.
The snapshot does not display request payloads, headers, parameters or job
messages, and the read does not follow steps, executors or action links.

`job_service.jobs(client)` 只读已声明清单中的现有作业。ID、状态、健康、进度及开始和结束时间
分别保留，零、空值和未上报不混同；不输出请求体、请求头、参数或消息，不读取步骤或执行器。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#existing-job-progress-inventory)

`client.power_equipment(root)` reads only the advertised service-level
power equipment summary. Reported health and rollup stay distinct. The six
declared equipment collection URIs are metadata; missing and null categories
are not guessed. The reader does not navigate to a distribution unit,
manager or chassis power subsystem, and it does not operate power equipment.

`client.power_equipment(root)` 只读服务根声明的供电设施摘要。设备健康与汇总状态分别保留，
六类设备只显示声明地址；不猜测未上报项，不访问配电单元、管理器或机箱电源子系统，不控制供电。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#service-root-power-equipment-summary)

`power.rack_pdus(client)` and `power.floor_pdus(client)` separately read the
advertised distribution units. Device type is the unit's own declared value,
not inferred from the collection label. `PowerCapacityVA` is the exact rated
apparent capacity in volt-amperes, not measured watts or current. These reads
do not access circuits, outlets, metric sources or transfer controls.

机架和楼层 PDU 分别按声明清单读取，清单类别不代替设备报告的类型。保留 VA 视在额定容量，
不转换成实测瓦数或电流，不访问电路、插座、指标来源或转换控制。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#rack-and-floor-power-distribution)

For a saved unit, `unit.asset_tag()` returns the reported tag as text.
`unit.location()` reads its service label, part context, part ordinal, rack offset
and reported offset units. `unit.production_date()` preserves the reported date-time text and offset.
`unit.hardware_version()` reads the vendor's hardware revision from `Version`.
`unit.user_label()` and `unit.uuid()` preserve the strings on the selected unit. An explicitly
unassigned `UserLabel` is an empty string. The schema allows a null UUID. The archive reader
also preserves an explicit null label if present, independently of a missing field.
Select the unit's full archive URI to display these values.

```sh
moon run examples/hardware --frozen --target native -- --power-distribution-asset-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/PowerEquipment/RackPDUs/R1
```

示例仅读取选中配电设备的归档记录。资产标签保留前导零，部件序号和机架偏移分别显示。
同一归档中的楼层 PDU 报告机架偏移 0，未报告部件序号。生产日期保留原文与时区偏移，硬件版本独立于固件版本。
示例分别显示所选 PDU 的用户标签和 UUID。未分配的标签显示为 `""`，未报告与显式 `null` 各自保留。

The same selected unit metadata is available from the separately advertised
`electrical_buses(client)`, `power_shelves(client)`, `switchgear(client)`, and
`transfer_switches(client)` collections. The selected view does not interpret
transfer criteria or switch configuration and never follows attached circuits
or operates equipment. A unit's local ID is not a cross-category identity.

电气母线、电源架、开关设备和转换开关也独立按声明清单盘点。只展示身份、健康和额定容量，
不解释或修改切换配置、条件，不追踪相连电路；不按本地 ID 跨清单合并设备。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#facility-power-distribution-categories)

`unit.metrics(client)` follows only that distribution unit's declared metrics
resource. Its real watts, apparent VA, reported load, energy and lifetime
energy remain separate from each other and from the device's rated capacity.
Temperature and humidity use the supplied sensor excerpts; no source sensor
is fetched and no counters are reset.

配电单元实测值只按自身声明读取。实功率 W、视在功率 VA、负载、累计与全周期电能分别显示，
不与额定容量混用，不访问传感器来源或重置计数。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-distribution-observations)

`unit.mains(client)` and `unit.branches(client)` list the two declared
circuit collections independently. The device's reported circuit type, health,
voltage class, nominal frequency and rated current stay with the full URI.
No type is inferred from the collection; nominal/rated fields are not replaced
with live sensor observations. These readers do not operate breakers, reset
counters or follow other circuit links.

进线和支路按各自声明读取。保留电路类型、健康、标称电压等级、频率和额定电流，不由清单
推定类型或以实测值填补额定值；不操作断路器、不重置、不追踪其他线路。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-distribution-mains-and-branches)

`unit.feeders(client)` and `unit.subfeeds(client)` give the same selected
metadata for separately declared feeders and subfeeds. The reader does not
infer a feeder/subfeed path from any other collection or treat matching local
IDs as one circuit.

馈线和子馈线也按独立声明读取，不从其他清单推断 URI，不合并本地 ID 一致的不同线路。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-distribution-feeders-and-subfeeds)

`circuit.measurements()` reads the voltage, current, frequency, real power,
load and energy excerpts already present in that circuit. It makes no request,
does not substitute nominal or rated data, and does not sum phase readings.
Missing, null and zero remain distinct; source URIs are metadata only.

`circuit.polyphase_current_amps()` reads current by conductor and `circuit.polyphase_voltage_volts()` reads voltage by conductor pair. The same six pairs are available through `circuit.polyphase_power_watts()` and `circuit.polyphase_energy_kwh()`. Each power excerpt exposes `sensor.reading` in W and independently reported `apparent_va` in VA. Each energy excerpt exposes `sensor.reading` for the current accumulation period and `lifetime_kwh` for the sensor lifetime. `circuit.total_power_excerpt()` and `circuit.total_energy_excerpt()` read the same details from the separately reported circuit totals. `circuit.measurements()` still exposes the six scalar readings. The example reads only the selected Circuit and displays its saved sensor URIs.

Read `circuit.breaker_state()` for the overcurrent protection device, `power_state()` for the
circuit's reported power state and `power_state_in_transition()` for its delayed transition
flag. For example, a saved circuit can report `On` while a change is pending. Each field comes
directly from the selected circuit record, independently of the watt reading.

断路器状态、电路供电状态、延时过渡标志分项显示。归档保留未知状态文字、显式 `false`、字段缺失与 `null`。

The selected circuit's `user_label()` returns its user-assigned label, `critical_circuit()`
returns its reported critical designation, and `electrical_source_name()` returns the name
assigned to its upstream supply. The archive example displays the two names as text. An
empty name or a false designation remains distinct from a missing property or an explicit null.

所选电路的用户标签、关键电路标志和上游电源名称分别读取。归档示例仅展示名称，不访问或打印上游管理地址。

For a saved circuit, `phase_wiring_type()`, `voltage_type()` and `plug_type()` return the three
reported designations. The archive example lists them alongside `nominal_voltage`. For example,
the record declares `AC` and nominal `AC400V`, and reports 397.25 V between Line1 and Line2.
Each accessor preserves unrecognized strings, an explicit null and an omitted property.

电路的相线规格、电压类型和插头型号均读取本条记录。示例单列名义电压，实测电压按导体对显示。

Both Circuit and Outlet expose `electrical_context()` for the reported conductor combination and
`electrical_consumer_names()` for that resource's ordered, user-assigned labels. A present list can
be empty or contain duplicate labels, empty strings and null slots. Missing properties and explicit
nulls are distinct. The two archive modes print these fields for the selected record only.

电路和插座分别保留自身报告的导体组合和消费方名称。名称按原顺序显示，形似 URI 的名称也仅作文字。

The circuit's `unbalanced_current_percent()` and `unbalanced_voltage_percent()` each read a saved
sensor excerpt. Read `reading` for the reported percentage and `data_source_uri()` for its recorded
source. Omitting either excerpt leaves that measurement missing even when phase readings are present.

```sh
moon run examples/hardware --frozen --target native -- --circuit-phases-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A
```

电路多相电流按导体读取；电压、功率及能耗按已声明的导体对读取。每对的有功功率（W）、视在功率（VA）、本周期和生命周期能耗（kWh）分别保留。示例在各导体对之后单列该电路报告的总量和摘录来源。
电流和电压不平衡百分比分别读取电路自报的摘录。来源 URI 仅供显示。

`circuit.measurements()` 在本地读取电路响应已自带的电压、电流、频率、功率、负载及电能摘录。
不请求传感器、不以额定值补实测值、不合并各相读数；零、空值和未上报分别保留。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-circuit-measurements)

`unit.outlets(client)` reads only the unit's advertised outlet collection.
Receptacle type, voltage type and class, phase wiring, rated current and
health remain separate properties; neither voltage nor rating is inferred
from the receptacle or measured values. The inventory does not follow outlet
groups or circuits, fetch sensors, or operate the outlet.

配电单元的插座按其声明清单读取。插座规格、供电类型、标称电压等级、接线、额定电流和健康
分别记录，不由外形或实测值推导，不追踪群组、电路或传感器，也不操作插座。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-distribution-outlet-inventory)

`circuit.outlet_links()` and `outlet.branch_circuit_link()` expose two
independent declarations without requests. `circuit.outlets(client)` and
`outlet.branch_circuit(client)` provide explicitly requested one-hop reads.
An outlet's branch is not presumed reciprocal with another circuit's outlet
list, and its distribution-circuit links are not used as a fallback.

电路声明的插座列表与插座声明的支路独立展示，不假定互为反向关系。显式读取时只取一跳，
不以配电线路替代支路或通过本地 ID 猜测关系。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-circuit-outlet-topology)

`outlet.measurements()` decodes the reported outlet's scalar voltage, current,
frequency, real power, load and energy excerpts without a request. A measured
value does not establish whether the outlet is energized or safe. Missing
readings are not replaced by ratings or derived from polyphase excerpts.

The same saved outlet exposes `user_label()`, `power_state()` and `power_state_in_transition()`.
The transition flag reports a pending delayed change. The example shows an explicitly empty label
as `""` and preserves missing fields and nulls. Outlet `8` reports `On` and `false` at zero watts.

`outlet.polyphase_current_amps()` reads each conductor in amperes. `outlet.polyphase_voltage_volts()` reads the voltage for each named conductor pair. `outlet.total_power_excerpt()` reads the outlet's real power in W and apparent power in VA. `outlet.total_energy_excerpt()` reads period and lifetime energy in kWh. The archive example displays each reported source URI alongside its excerpt.

```sh
moon run examples/hardware --frozen --target native -- --outlet-phases-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/PowerEquipment/RackPDUs/R1/Outlets/7
```

把命令中的插座编号改为 `8`，可看到空标签、设备报告的 `On`、转换标志 `false` 和 0 W。
示例读取指定插座的归档，按导体显示电流，按导体对显示电压，并单列插座自身报告的 W、VA、本周期及生命周期 kWh。

`outlet.measurements()` 只解码已有插座摘录。实测值不作为通电或安全判断，不以额定值或其他相
的读数填补，也不访问传感器或操作插座。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-outlet-measurements)

`unit.outlet_groups(client)` lists the advertised group resources. It shows
group type, health and separate ordered outlet and nested-group URIs, without
expanding group membership or deriving group health from outlets. It does not
operate, reset or reconfigure a group.

插座组只按配电单元声明的清单读取。分别展示组类型、健康、成员插座和下级组 URI，不递归
展开、不用成员状态代替组健康，也不控制、重置或修改分组。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-outlet-group-inventory)

`unit.mains_redundancy()` reads the single reported input group, while
`unit.distribution_redundancy()` reads the declared groups for distribution
units. Group health stays distinct from unit health. No member is fetched,
legacy power-supply groups are not a fallback, and these declarations do not
verify failover or available capacity.

进线冗余单组与配电单元冗余组列表独立读取，组健康不代替设备健康；不抓成员、不借用旧电源冗余组，
不推断故障切换能力或可用容量。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-power-distribution-redundancy)

`manager.diagnostic_data(client)` reads the selected manager's advertised
diagnostic resource. It reports the service root's uptime in seconds,
free storage in KiB and optional boot-stage durations as separate
observations. Uptime is not host or process uptime. The inventory example
does not display process command lines, and these readings are not
a basis for alerts or actions. The read does not reset data.

`manager.diagnostic_data(client)` 只读该管理器明示的诊断资源，分别保留服务根运行秒数、
空闲 KiB 和各阶段启动时长。不是操作系统或进程运行时间，不展示进程命令，不据此自动告警、
操作或重置。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#manager-reported-diagnostic-summary)

The already fetched diagnostic data also exposes optional
`memory_statistics()` and `memory_ecc_statistics()`. Available memory
and free memory are distinct reported bytes; used memory is not recomputed
if omitted or null. ECC counts belong to the manager, not the host DIMMs,
and do not trigger alerts or actions.

可从同一诊断资源独立读取管理器内存字节及 ECC 计数。可用与空闲内存分开，未报告的已用
字节不补算；管理器 ECC 不等于计算主机 DIMM 错误，也不据此告警或执行动作。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#manager-reported-memory-and-ecc)

`processor_statistics()` and `i2c_buses()` read optional manager-level
CPU percentages and reported bus counters from that same resource. It
preserves repeated bus labels as separate entries in the reported order,
without summing them or performing any bus operation. No per-process
arguments are read into the typed view or shown in the example.

同一资源可按原值读取管理器 CPU 百分比与 I²C 计数。重复总线名称按条目和原顺序保留，
不合计、不执行总线操作，不在类型摘要或示例中显示进程参数。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#manager-reported-processor-and-bus-summary)

`manager.managed_system_uris()` and `manager.managed_chassis_uris()`
show the separate declared link arrays and preserve missing versus null.
`manager.managed_systems(client)` and `manager.managed_chassis(client)`
read only the chosen array, retaining order of readable items and failures by
full URI. The snapshot prints declarations without fetching those resources
a second time. A manager's own physical chassis is a separate relationship
and never fills or contributes to either set.

两个 URI 接口展示管理器明示的系统与机箱关联，区分缺失与空值。显式读取某组时，
保留可读项的声明顺序，并按完整 URI 记录失败。快照仅打印关系地址，不重复读取；
管理器自身所在机箱是独立关系，不补填任一集合。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#manager-declared-systems-and-chassis)

For physical placement, `manager.containing_chassis_uri()` and
`chassis.contained_manager_uris()` expose the two separately declared
directions. `containing_chassis(client)` and `contained_managers(client)`
only read the explicit link or links. Neither direction fills the other,
and neither falls back to or implies management responsibility. The
snapshot labels physical placement separately and does not refetch peers.

物理位置的两个方向分别取各自声明的 URI；显式读取不会沿关系继续展开。两个方向不互相
补填，也不由管理关系推断物理位置。快照分别标注物理与管理关系，不重复读取资源。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#manager-physical-chassis-placement)

The system and chassis `managing_manager_uris()` and
`managing_managers(client)` read their own `Links.ManagedBy`; they do not
derive a missing declaration by reversing a manager's inventory or using
the same chassis's physical containment. The snapshot displays only the
resource's own declaration and does not refetch the manager.

系统与机箱各按自身明确声明的 `Links.ManagedBy` 查询；不反推管理器的清单，也不以物理
位置推断管理责任。快照仅打印资源自己的声明，不重复读取管理器。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#system-and-chassis-managing-peers)

`chassis.parent_chassis_uri()` and `chassis.child_chassis_uris()`
report their own declared immediate enclosure links. With a client,
`parent_chassis(client)` and `child_chassis(client)` fetch that one level
without deriving a missing direction, opening a facility, or treating
a path prefix as physical containment. The snapshot displays declarations
from its existing chassis entries rather than walking the hierarchy.

机箱仅按声明读取直接容器和子机箱，不从 URI 前缀、反向关系或设施地址推断层级。
快照只展示现有机箱的关系声明，不递归读取。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#direct-chassis-enclosure-links)

`chassis.contained_system_uris()` and `chassis.contained_systems(client)`
read the chassis's own `Links.ComputerSystems` declaration. It describes
directly contained systems, not every system that names this chassis or
a child. The snapshot prints it separately from “Declared by system,”
which indexes the existing `ComputerSystem.Links.Chassis` declarations.

机箱直属系统清单独立读取机箱自身的 `Links.ComputerSystems`，不由系统端的机箱
声明反推，也不把子机箱的系统并入。快照将两种来源分开显示。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-directly-contained-systems)

`client.list_facilities(root)` reads the explicitly advertised facility
collection; `list_referenced_facilities(uri)` accepts an already known
collection, and `get_facility(uri)` reads an already known member. The
selected view reports identity, facility type, and distinct health,
rollup, and state. It follows standard continuation without automatically
expanding or opening a facility's equipment, location details, or metrics.

Use `facility.location()` for the selected facility's `Location.PartLocation.ServiceLabel`
and `Location.PartLocationContext`. The example reads a single saved record and displays
only these two fields. In this archive, `floor-demo` reports a location, `room-demo` omits it
and `annex-demo` reports null.

```sh
moon run examples/hardware --frozen --target native -- --facility-location-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Facilities/floor-demo
```

设施位置示例只展示所选设施自报的服务标签和位置上下文。可用同一归档中的
`room-demo` 和 `annex-demo` 分别查看缺失和显式空值。

设施清单只读取服务根明确声明的 `Facilities` 集合，亦可显式读取已知集合或设施。
类型和各状态字段按报告值保留；只跟标准续页，不自动展开，也不跟随设备、位置细节或指标。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-facility-collection-summary)

`chassis.facility_uri()` and `facility.contained_chassis_uris()` expose
the two separately declared directions. `chassis.facility(client)` and
`facility.contained_chassis(client)` only read the requested immediate
declaration. A chassis without its own facility link does not inherit
the parent's facility, and a facility does not gather a child facility's
chassis. The snapshot labels links without refetching peers.

机箱与设施各自声明归属关系；显式读取也只读取所选方向的直接目标。机箱不会继承父机箱
的设施，设施不会沿子设施汇总机箱。快照仅打印声明，不重复读取。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#facility-and-chassis-placement)

Use `facility.environment_metrics(client)` for the facility's environment
and `facility.ambient_metrics(client)` for its separately declared outdoor
readings. Neither fills missing or null values from the other. Both reuse
the guarded expanded-first reader. Sensor source URIs are reported metadata,
never requests; the example labels the two scopes and keeps units and
missing/null/zero readings distinct.

设施环境与室外环境各读自身明确声明的资源，不互相补值。使用已有展开读取规则；
传感器来源地址只作元数据，不访问。快照分别标注两类范围并保留单位及缺失、空与零。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#facility-and-outdoor-environment-readings)

`facility.power_domains_uri()` shows the facility's declared DCIM power
domain collection. `facility.power_domains(client)` lists its reported
domain identities and independent status fields; explicit known-URI
collection and member reads are also available. None of these reads
traverses the domain's power distribution equipment or changes power state.

只按设施声明或显式传入的已知 URI 读取 DCIM 电源域清单及各状态字段；
不跟随配电设备，不改变电源状态。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#facility-power-domain-summaries)

`domain.rack_pdu_uris()` and `domain.floor_pdu_uris()` show the domain's
two declared PDU roles, independently of service-wide collections.
Explicit `rack_pdus(client)` and `floor_pdus(client)` read those summaries
without inferring equipment type, combining shared short IDs, or visiting
metrics, circuits or other equipment. The snapshot shows only the addresses.

电源域的机架与楼层 PDU 分别读取本域的声明，不使用服务全局集合补齐。显式读取有对应
摘要，不根据角色补类型、不按短 ID 合并，也不读取指标或电路。快照只显示地址。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-domain-rack-and-floor-pdu-declarations)

The domain also exposes `electrical_bus_uris()`, `power_shelf_uris()`,
`switchgear_uris()` and `transfer_switch_uris()`, with matching explicit
summary reads. Each role uses only its own link array. A missing report
does not borrow another role or a root-level collection. The snapshot
labels each declared role without visiting a device twice.

电源域还可分别显示电气总线、电源架、开关设备和转换开关的声明，或显式读取对应摘要。
缺失的角色不使用其他角色或根服务集合补齐；示例不重复读取设备。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#power-domain-distribution-role-declarations)

A facility and a power domain each expose their own
`managing_manager_uris()` and `managing_managers(client)` from
`Links.ManagedBy`. The domain does not inherit the facility's declarations,
and neither read opens equipment, diagnostics or manager actions.
The snapshot displays only each declaring resource's addresses.

设施和电源域分别读取自身明确声明的管理器；电源域不继承设施的声明，不查询设备、
诊断或任何管理动作。快照只展示各自的地址。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#facility-and-power-domain-managing-peers)

`facility.parent_facility_uri()` and `facility.child_facility_uris()`
show independent declarations for immediate containing and contained
facilities. `parent_facility(client)` and `child_facilities(client)` read
only the selected links. They do not walk the hierarchy, derive reciprocal
relationships from URIs, or open chassis inside either location.
The snapshot displays the observed links without rereading locations.

设施可读取自身声明的直接父设施与子设施，两个方向独立；不按 URI 或反向关系推断，
也不进入深层设施或机箱。快照仅打印声明，不重复读取设施。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#direct-facility-enclosure-links)

A facility's CDU, cooling loop and immersion unit declarations are
available as `cdu_uris()`, `cooling_loop_uris()`, and
`immersion_unit_uris()`, with corresponding explicit summary reads.
They neither replace the service-wide cooling collections nor draw from
descendant facilities. The snapshot displays role URIs instead of
opening the same equipment twice.

设施分别声明 CDU、冷却回路及浸没单元，按各自角色读取地址或摘要；不走全局清单或
子设施补齐，也不读取设备内部组件。示例仅显示地址，不重复读取。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#facility-declared-cooling-equipment)

The facility's six direct power distribution role accessors use only its
own links. Rack and floor PDUs, electrical buses, power shelves,
switchgear and transfer switches can be read role by role; neither a
power domain nor the service-wide equipment catalog supplies missing
declarations. The snapshot labels facility and power domain roles
separately and does not refetch these devices.

设施自己的六类配电设备分别按直接链接读取，不用电源域或全局清单补齐。快照将设施和
电源域的角色分别标注，不重复读取设备，也不进入控制或下级电路。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#facility-declared-distribution-equipment)

`chassis.power_distribution_uri()` describes a declared contained
distribution unit, whereas `chassis.power_outlet_uris()` lists the
outlets reported as supplying the chassis. The two explicit summary
reads use just their respective direct declarations. Neither follows a
parent chassis, older `PoweredBy` links, circuits, or control operations.
The offline report prints the declarations separately without fetching
the same equipment again.

机箱内置配电单元和声明供电的插座是不同关系，显式读取不使用父机箱或旧
`PoweredBy` 补齐，也不访问电路或执行供电操作。示例分别显示声明，不重复查询。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-contained-distribution-and-supplying-outlets)

`chassis.fan_uris()` and `chassis.power_supply_uris()` return modern
standalone components only when the chassis directly declares them.
`fans(client)` and `power_supplies(client)` can read the corresponding
summaries; these calls do not probe the parent, the thermal or power
subsystem, or their legacy equivalents. The snapshot labels these
observed declarations separately from its subsystem inventory.

机箱只有明确声明时才返回独立 Fan 和 PowerSupply；显式读取不向父机箱、新旧冷热/电源
子系统推断或补查。快照将这些声明与子系统清单分别显示。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-direct-fan-and-power-supply-links)

`chassis.connected_cooling_loop_uris()` describes a direct connection.
The loop's `containing_chassis_uri()` and `containing_facility_uri()`
describe its separately declared physical locations. Each has a scoped
explicit summary read. A connected chassis need not contain the loop;
the snapshot keeps these roles separate and does not infer or traverse
relationships from them.

机箱连接的冷却回路与回路自身的物理机箱、设施是不同关系；按各自直接声明读取，
不互相推断，也不自动查询下级设备。示例分别显示连接与物理位置。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#cooling-loop-connectivity-and-placement)

A cooling unit separately declares its containing facility, and
the unit and loop each expose their own `managing_manager_uris()`
and `managing_managers(client)`. These reads do not inherit managers
from the facility, probe a physical chassis, or use `CoolingManagerURI`
as a request target. The snapshot prints the declarations only.

冷却单元可单独声明所在设施，单元与回路各自声明管理器；不从所在设施继承管理，
不探测机箱，不访问 `CoolingManagerURI`。示例只显示明示地址。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#cooling-equipment-facility-and-managers)

Storage subsystem `enclosure_uris()` and
`hosting_storage_system_uris()` expose two independent declarations.
`enclosures(client)` and `hosting_storage_systems(client)` read only
their explicitly linked chassis and system summaries. They do not
infer a host from the subsystem's URI, enumerate the service's
`StorageSystems` collection, query NVMe discovery, or open inventories
on either target. The snapshot prints the declarations separately.

存储子系统分别声明连接的机箱与宿主存储系统，按各自明示地址读取摘要；不从路径推断宿主，
不枚举根 `StorageSystems`、读取 NVMe 发现，或沿链接打开下级清单。示例分别显示声明。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#storage-enclosures-and-hosting-systems)

`client.list_storage_systems(root)` reads the explicitly advertised
storage-server collection rather than filtering `Systems` or querying
`StorageServices`. `system.hosting_roles()` preserves the reported
order, spelling, and missing/null/empty distinctions. The model does not
invent `StorageServer` when the service fails to report it and does not
visit a listed system's storage. The snapshot has a separately labeled
storage-server summary.

根 `StorageSystems` 只按服务声明读取，不筛选普通系统或合并 `StorageServices`。
宿主角色保留顺序、原值和缺失/空状态，不补 `StorageServer`，也不访问该系统的下级存储。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-storage-system-catalog-and-roles)

`drive.containing_chassis_uri()` and `drive.storage_subsystem_uri()`
read the drive's explicitly declared physical and storage relationships.
The corresponding client reads visit only that enclosing chassis or
storage summary. Missing or null declarations are not guessed from
the drive path, a volume, or a chassis index. A directly declared
but unavailable target keeps its HTTP failure. The snapshot prints the
two declarations without rereading the target resources.

磁盘各自明示的所在机箱与所属存储子系统是不同关系；只读相应摘要，不从路径、卷或机箱
索引推断。声明目标不可读时保留 HTTP 失败；快照分别显示声明，不重复读资源。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#drive-enclosure-and-storage-declarations)

`drive.storage_pool_uris()` reflects a drive's declared pool membership.
`pool.dedicated_spare_drive_uris()` instead reflects currently assigned
dedicated spares for that pool. Both can be read explicitly as target
summaries. A pool member is not inferred to be a spare, a pool spare does
not imply a reverse membership declaration, and volume spares are not used
as a fallback. The snapshot labels pool spares separately from RAID volume spares.

磁盘所属池、池的专用备用盘、卷的专用备用盘是独立声明，不相互推断或补齐。
显式读取只访问各自目标摘要；快照将池备用盘与 RAID 卷备用盘分开显示。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#drive-pool-membership-and-pool-dedicated-spares)

The pool's `owning_storage_resource_uri()` and
`owning_storage_resource(client)` report and read its explicitly declared
Storage owner; they do not derive an owner from the URI.
`allocated_pools_uri()` and `allocated_pools(client)` expose only the
directly allocated child collection, with bounded continuation.
Neither follows a child's allocations or substitutes allocated volumes.
The snapshot shows a child pool summary and the declared owner without
opening the owner's inventories.

存储池的所有者按明示链接读取，不由路径推断。直属分配池按明确集合及续页读取，
不进入子池分配，也不把已分配卷当作池；快照展示子池和声明的所有者地址。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#storage-pool-owners-and-direct-allocations)

`pool.spare_resource_set_uris()` and `spare_resource_sets(client)`
expose declared spare-set summaries independently of dedicated drives.
Each keeps reported online availability, resource type, and the original
provisioning and replenishment strings. Missing, null, and false stay
distinct. The snapshot does not show storage location details or visit
on-hand spares and replacement sets; there are no provisioning operations.

池声明的备用资源组与专用备用盘分开读取，保留线上状态、类型和原样供应/补充时长，
区分缺失、空值与 false。不显示存放位置，不跟随实物或替换组，不执行分配。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#storage-pool-spare-resource-set-summaries)

`drive.pcie_function_uris()` and
`drive.network_device_function_uris()` are separate reported arrays.
Their explicit summary reads do not consult endpoints, a function's own
other associations, metrics, or settings. The snapshot labels these
drive declarations without reading the functions again.

磁盘声明的 PCIe 功能与网络设备功能各自保留；读取摘要不跟端点、反向关系、指标或设置。
快照只展示磁盘自己的声明，不重复读取功能。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#drive-pcie-and-network-function-declarations)

`drive.active_software_image_uri()` and
`active_software_image(client)` use only the reported active metadata link.
`software_image_uris()` and `software_images(client)` use the separate
applicable metadata list. The active result is never inferred from version
or the applicability list. Only SoftwareInventory metadata is read:
no binary downloads, activation, update, or related-item navigation.
The snapshot shows the active version and applicable declarations apart.

磁盘当前活动固件只取明示元数据链接，适用镜像清单独立，不按版本或列表猜活动项。
只读元数据，不下载、激活、更新或跟随关联资源。快照分别显示活动版本和适用地址。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#drive-active-and-applicable-firmware-metadata)

Manager firmware supports the same separate active and applicable image
metadata reads: `manager.active_software_image(client)` and
`manager.software_images(client)`. The manager's `FirmwareVersion`
remains an independent reported string, never a fallback or a way to
select an image. Example output distinguishes both values and does not
show or fetch a firmware payload link.

管理器的活动和适用固件只按各自明示链接读取元数据；原 `FirmwareVersion` 是独立报告值，
不作补值或镜像选择。示例分别展示，不显示或查询固件文件地址。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#manager-active-and-applicable-firmware-metadata)

`root.manager_providing_service_uri()` reads the single declared service
provider link; `client.manager_providing_service(root)` reads that
manager's summary only. The first Managers member, a conventional ID,
and login/session data are not fallbacks. An explicit unavailable
provider is an error, not an absent declaration. The snapshot prints the
role without opening the provider again.

根服务提供方按唯一明示链接读取，不以管理器清单第一项、常见 ID、登录或会话补齐。
声明目标不可读保留错误；快照仅显示地址，不重复查询管理器。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-redfish-service-provider)

A manager's `managed_manager_uris()` and
`managing_manager_uris()` are separate arrays. The corresponding
explicit summary reads visit only the named peers, without following
their own links or inferring a reciprocal relationship.
The snapshot shows only declared peer addresses.

管理器声明的被管理方、管理方各自独立，只显式读取对应摘要，不递归或反推双向关系。
快照仅显示明示的同类资源地址。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#manager-managed-and-managing-peers)

`client.list_managers(root)` uses the already fetched root's
`Managers` declaration to return typed summaries and per-URI failures
across bounded continuation. It is additive to the existing raw
`client.managers()`. A root with no collection does not substitute its
providing manager; the list does not follow diagnostics or peer
relationships. The snapshot keeps readable summaries when a member
is unavailable.

已有服务根的 `Managers` 可按分页读取类型化摘要，部分失败按 URI 保留。
原始 `managers()` 保持不变；不拿提供方补齐，也不遍历诊断或管理关系。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-typed-manager-catalog)

`pool.classes_of_service_uri()` and `classes_of_service(client)`
read the pool's explicit support catalog. Class summaries report
resource identity and the version string as provided. There is no class
selection, policy interpretation or traversal into the lines of service;
the example displays only the summary version and URI.

存储池按明示集合读取服务等级，保留身份与原版本，不选择等级、不查询或解读策略细项，
也不修改配置。快照只显示地址与版本。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#storage-pool-class-of-service-catalog)

`storage_service.classes_of_service(client)` reads the service's
own catalog independently of any pool. `default_class_of_service(client)`
reads the modern top-level declaration, using expanded metadata once
when supplied. Neither the catalog's first entry nor the deprecated
`Links` form fills an absent default. The snapshot distinguishes the
reported default from the supported class list without selecting a class.

存储服务自己的等级目录独立于各池。默认级别只读现代顶层声明，已展开元数据先用一次，
不以目录第一项或弃用的 `Links` 补齐；不选择或修改策略。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#storage-service-default-and-class-catalog)

`storage_service.spare_resource_set_uris()` and
`spare_resource_sets(client)` use the service's own top-level links, not
its pools or a nested alias. A previously known collection can also be
read via `list_referenced_spare_resource_sets(uri)`. Both produce
summary metadata without opening on-hand spares, location details or
replacement sets. The snapshot labels service and pool summaries separately.

存储服务的备用组按其顶层明示链接读取，不以池级备用组或同名嵌套字段补齐；也可显式
读取已知目录。两种入口只读摘要，不跟随实物、位置、替换组。快照区分服务和池。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#storage-service-spare-resource-sets)

On a saved Swordfish FileShare v1.3.0, `resource.file_share()` reads the
reported quota type (such as `Soft` or `Hard`), the remaining and total quota
in bytes, and the separately reported `RemainingCapacityPercent`. All four
fields preserve omission and explicit null. Byte counts retain exact integer
values and the quota type retains unfamiliar text. The built-in example
reads a synthetic record with 250 quota bytes remaining out of 1000 and
a reported remaining capacity of 37%.

Call `resource.file_share_capabilities()` on the same saved resource to read
`FileSharingProtocols`, `CASupported` (SMB continuous availability support),
and `ReplicationEnabled`. The protocol list preserves order, duplicates,
unfamiliar names and null entries. Each flag keeps its own reported value.
For example, listing SMB leaves continuous availability unknown when the flag
is absent. These observations require only the share's saved metadata.

Use `resource.file_share_health()` for the share's reported `Status.State`,
`Status.Health`, `Status.HealthRollup` and `LowSpaceWarningThresholdPercents`.
The array retains its reported order, duplicates, zeroes and null entries.
An empty list, an explicit null and an omitted field remain distinguishable.
The example reports 37% remaining, health `OK` and thresholds of 50%, 10%
and 25% in that order. Reading these fields performs no alert evaluation.

```sh
moon run examples/hardware --frozen --target native -- --file-share-quota-demo
```

`storage_service.file_systems(client)` reads only the explicit
Swordfish `FileSystems` metadata collection. The selected model retains
block size and the reported `Capacity.Data` byte fields;
`RemainingCapacity` is neither substituted nor computed. An explicitly
known collection or member URI can also be read. The snapshot does not
show or open shares, mount filesystems, read contents, or follow metrics.

Swordfish 文件系统目录只读取声明的元数据，保留块大小与明确报告的数据容量字节；
不以剩余容量补值或计算。可显式读取已知 URI，不展示或访问共享文件、挂载、读取内容或指标。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-file-system-metadata)

On a saved file system, `identifiers()` reads the root `Identifiers` in order
and preserves duplicate names, null rows, empty lists and each field's
presence. `recoverable_capacity_source_count()` reads the reported number of
capacity sources available if an equivalent source fails. The count is an
independent `Field[Int64]`. Zero, null and omission remain distinct even when
the record includes capacity bytes or a capacity-source list.

On that same saved file system, `replica_info()` reads the inline
`ReplicaInfo` object with the same typed view used for volumes and
consistency groups. The demo shows the reported legacy role, current state,
percent synced and whether synchronization is maintained. Each field has
its own presence, including an explicit zero percent or false flag. The
accessor reads only the selected record and requires no target records.

```sh
moon run examples/hardware --frozen --target native -- --storage-identifiers-demo
```

`file_system.metrics(client)` reads only the explicitly advertised
modern resource. It keeps compression, deduplication and thin provisioning
savings independent, and decodes I/O counts, KiB and duration text as
reported. It does not use the deprecated embedded `IOStatistics`, derive
capacity, or open shares or files. The offline snapshot shows measurements
separately from the file system's metadata.

For older saved records, `file_system.embedded_io_statistics()` and
`volume.embedded_io_statistics()` decode the root `IOStatistics`. This property
was deprecated in FileSystem v1.4.0 and Volume v1.10.0. Each accessor reads
only its owner's counters, KiB totals and reported duration strings. For a
separately saved metrics record, use its typed `io_statistics()` accessor.
The `--volume-metrics-demo` example shows all four sources side by side.

文件系统指标只读取明示的现代资源，保留压缩、去重和精简节省字节及 I/O 次数、KiB、
原时长。未声明时不借弃用的内嵌统计，不据此算容量或访问共享内容。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-file-system-savings-and-io)

`file_system.remaining_data_capacity()` and
`remaining_capacity_percent()` expose separate reported fields on the
existing metadata. They do not compute, substitute, or clamp values
from allocated capacity or savings metrics. The snapshot labels the
reported remaining bytes and percentage independently.

文件系统剩余数据容量与剩余比例各取原报告，不根据已分配字节或节省指标计算、补齐或限值。
快照分别标注，读取不产生额外请求。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-file-system-remaining-capacity)

File-system `cluster_size_bytes()` and
`max_file_name_length_bytes()` expose reported allocation geometry and
the filename byte limit, without substituting block size or converting
bytes to character counts. `case_preserved()` and `case_sensitive()`
are independent observations. None of these properties require opening
the filesystem, a share, or any file to measure it.

文件系统的分配簇大小、文件名字节上限与块大小分别保留，不转换成字符数。保留大小写与
区分大小写是两个独立字段；不打开共享或文件来实测。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#file-system-geometry-and-naming-metadata)

File-system `access_capabilities()` and `character_code_sets()` report
ordered capabilities and character encodings exactly as described by the
existing metadata, including null entries and unfamiliar names. They do not
check effective permissions, select an encoding, or access file contents.

文件系统的访问能力和字符编码仅显示资源自报的元数据，保留顺序、空项与未识别名称；
不判断访问权限、不选定编码、不读取共享或文件内容。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-file-system-access-and-encodings)

File-system `capacity_sources()` reports the supplied capacity-source
rows in order, with exact Data, Metadata and Snapshot byte counts from
each row. `capacity_sources_count()` is the separate reported count,
not the number of rows received. These reads do not sum the rows into a
total or visit provider, class-of-service, share or file references.

文件系统的容量来源仅显示本次提供的内联行及精确的三类字节数；声明总数独立于本次收到的行数。
不合计、不推断分配，也不访问提供方、服务级别或共享。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#file-system-inline-capacity-sources)

`file_system.class_of_service_uri()` reads the file system's own
`Links.ClassOfService` declaration. The explicit
`file_system.class_of_service(client)` call reads just that class's
summary, not a service default or its protection/security lines.
An absent or null link makes no request.

文件系统的服务级别只从 `Links.ClassOfService` 声明读取。显式调用只取该级别的摘要；
不借用服务默认值，不读取保护或安全细项。缺失或 null 均不额外请求。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#file-system-declared-class-of-service)

For a file system, `replication_enabled()` is its reported state;
`replica_target_uris()` and `replica_targets_count()` expose only its
modern target declarations and separate reported count. A replica URI
is returned as metadata, even when it names another service. None of
these accessors reads a target, traverses a legacy replica collection,
or changes replication.

文件系统复制开关、现代目标地址和原报告数量分别呈现；即使 URI 属于远端也仅作元数据。
不访问目标、不走弃用的副本集合、不更改复制。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-file-system-replica-targets)

`client.list_root_storage(root)` follows only the service root's
declared `Storage` collection. It returns readable storage subsystem
summaries in service order and failures keyed by URI. It is separate
from an individual system's `Storage`, the `StorageServices` directory,
and `StorageSystems` (storage-host systems). A subsystem's advertised
`storage.volumes(client)` is an explicit, separate read. The offline
snapshot then uses each displayed volume's own member and dedicated-spare
declarations, and retains successful drives plus the failed URI with its
role. It does not turn the storage subsystem's drive list into a volume
membership list or walk other subsystem links.

`client.list_root_storage(root)` 仅跟根的 `Storage` 目录，保留可读盘阵顺序和失败 URI；
不混用系统内存储、`StorageServices` 或存储主机。读卷需要单独调用盘阵明示的接口；
只按卷各自声明的成员与专用热备读取，成员 404 不移入其他角色。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-root-storage-and-volume-inventory)

`client.list_storage_services(root)` lists advertised Swordfish storage
service summaries. Service health and its drive, pool and volume collection
declarations are separate from root or system `Storage` inventory. These
reads do not visit devices, pools, exports, endpoints or provisioning policy.

`list_storage_services(root)` 只按根服务声明盘点 Swordfish 存储服务摘要。服务健康和其声明的
磁盘、存储池、卷地址，不替代根或计算系统的 `Storage`；不访问子项、访问端点或配置策略。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#swordfish-storage-service-summaries)

Inspect `service.hosting_system_uri()` for the service's own `Links.HostingSystem`.
Call `service.hosting_system(client)` to read that resource in one hop. The returned
`Resource` exposes the host's URI, ID, name and reported type. A missing field stays
`Missing`, a null or empty link has no target, and a failed read of a declared
host propagates its error.

服务宿主只取自 `Links.HostingSystem`。检查 URI 时不会读取宿主。显式读取止于宿主
资源本身，即使服务 URI 位于某个系统下，也不会用路径或系统目录推断归属。
[宿主声明、缺失与 404 对照](gofish/PUBLIC-EVIDENCE.md#declared-storage-service-host)

Use `service.consistency_groups(client)` for consistency group identities and
types. Use `service.storage_groups(client)` for legacy storage groups and
their inline LUN mappings. Each reads its own top-level collection link, follows
its continuation pages and returns readable groups in declaration order. Check
`failures` for unreadable member URIs. Reading either list stops at the groups.

存储服务的两个组集合分别按顶层声明读取。某个成员返回 404 时，仍保留后续页上的
可读组。旧的 `StorageGroups` 未声明时不会改读 `Connections`；读取组摘要也不会
继续读取组内的卷、父组或子组。[分页与逐项失败对照](gofish/PUBLIC-EVIDENCE.md#storage-service-group-collections)

Call `service.endpoint_groups(client)` to inventory the groups in the service's
`EndpointGroups` collection. Read each group's `resource` for its identity and
`group_type` for its reported role. The reader follows collection pages and records
failed members by URI. It stops at the group summary.

端点组角色取自组自身的 `GroupType`，缺失和 null 分别保留。服务未声明
`EndpointGroups` 时不会拼接旧的客户端组与服务器组，也不会访问成员端点或连接。
[角色与分页对照](gofish/PUBLIC-EVIDENCE.md#storage-service-endpoint-groups)

Call `service.endpoints(client)` to list the endpoints a storage service advertises
through its own `Endpoints` collection. It returns `Endpoint` records in page
order and records unreadable members in `failures`. A service can list endpoints
that belong to none of its reported groups.

服务端点清单按顶层 `Endpoints` 集合分页读取。没有声明集合链接时，返回空结果，
不查询端点组。可读成员保留各自的身份和协议，单项失败可按 URI 查询。
[服务端点集合对照](gofish/PUBLIC-EVIDENCE.md#storage-service-endpoint-collection)

Call `endpoint.identifiers()` on a saved endpoint to read its own ordered
`VolumeIdentifier` rows. Each row keeps the reported name and format text.
The endpoint URI identifies the record even when peers report the same value.
Identifiers on connected entities belong to those entities.
[端点标识与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-endpoint-identifiers)

Use `endpoint.connected_entities()` for the saved `ConnectedEntities` array.
Each row exposes its reported `entity_role` and its own ordered `identifiers`.
The same name can occur on multiple rows. A missing role remains missing even
when the entity type is present. The accessor reads inline data only.
[关联实体角色、标识和复现命令](gofish/PUBLIC-EVIDENCE.md#reported-endpoint-connected-entities)

Use `group.endpoint_uris()` to inspect the group's declared `Links.Endpoints`
in order, including URIs absent from a saved inventory. With a replay client,
`group.endpoints(client)` reads those member records in one hop. Each readable
endpoint reports its URI, ID, name and optional `endpoint_protocol`. Look up
unreadable members by URI in `failures`.

端点组的 `endpoint_uris()` 区分未报告、null 和空数组。用保存清单读取成员时，
遇到未收录的 URI 会保留其 404 和其余可读成员的顺序。读取止于端点记录。
[组成员对照](gofish/PUBLIC-EVIDENCE.md#declared-endpoint-group-members)

With a saved inventory, `service.connections(client)` follows the service's
`Connections` collection and returns each record's `uri`, `id`, `name` and
`connection_type`. Inspect `initiator_endpoint_group_uris` and
`target_endpoint_group_uris` independently. Both keep the reported order,
including references whose group was never captured. Check `failures` for
unreadable records alongside the readable `items`.

用 `Client::from_inventory` 盘点保存的连接记录时，发起方、目标方组引用各自保留缺失、
null 和空数组的区别。读取止于记录本身，引用不触发组查询或网络连接。
[保存清单与固定版本对照](gofish/PUBLIC-EVIDENCE.md#saved-storage-service-connections)

Read `connection.status` for the connection record and `endpoint.status`
for the endpoint record. Both expose the resource's own `state`, `health`
and `health_rollup`. A saved connection can report `Enabled` while its
target endpoint reports `Disabled`. A link alone supplies no status.

连接记录和端点的运行状态、健康及汇总健康分别读取。即使关联端点报告健康，
未声明 `Status` 的连接记录仍返回 `Missing`。
[合成清单与固定参考对照](gofish/PUBLIC-EVIDENCE.md#reported-connection-and-endpoint-status)

For a selected Swordfish storage service, `service.metrics(client)`
reads the service's own declared current savings and optional I/O totals.
It does not add or substitute subordinate compute storage, pool or volume
readings. A supplied expanded result is used once before a linked read.

`service.metrics(client)` 读取 Swordfish 存储服务自身的节省量与可选 I/O 数据；
不累加或替代计算存储、池、卷的读数。有内联结果时先用一次，再读取明示链接。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#swordfish-storage-service-reported-metrics)

`service.drives(client)` and `service.volumes(client)` separately read the
physical-media and logical-volume collections declared by one Swordfish
storage service. They reuse the existing drive and volume field contracts;
local IDs may match without indicating the same resource. These reads do not
follow a drive or volume's links, inspect exports or allocate storage.

同一存储服务的物理磁盘和逻辑卷独立按声明读取，沿用现有字段规格。短 ID 相同不合并为同一资源；
不追踪成员关联、不读取导出端点或执行分配。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#swordfish-service-drives-and-volumes)

`service.storage_pools(client)` lists pools declared by one Swordfish storage
service; `client.get_storage_pool(uri)` reads a selected pool. The typed
capacity summary preserves the independent Data, Metadata and Snapshot
categories and their reported integer byte counts. Zero, null and omitted
values are distinct; observed capacity is not an allocation or free-space
calculation. These reads do not follow capacity sources, backing devices,
allocated volumes or metrics.

`storage_pools(client)` 只列出该 Swordfish 服务明示的存储池，也可用 URI 单独读取。
分别显示数据、元数据和快照的原始整数字节数，区分零、空值与未报告；不计算可用空间，
不访问容量来源、后端设备、已分配卷或指标。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#swordfish-storage-pool-capacities)

On a saved `StoragePool`, `pool_type()` reads the legacy `PoolType` array,
deprecated in v1.7.0. `supported_pool_types()`, `supported_provisioning_policies()`
and `supported_raid_types()` each read the corresponding supported values from
the same record. All four lists preserve order, duplicates, unknown text and
null entries. Missing, explicit null and an empty list remain distinct.
Read actual allocations separately from these reported capabilities.

The same demo shows the pool's reported `MaxBlockSizeBytes` and deprecated
`BlockSizeBytes`. Call `max_block_size_bytes()` or `block_size_bytes()` to
read either unsigned byte count independently. Both preserve zero, null and
missing. The single inline `identifier()` exposes `DurableName` and
`DurableNameFormat`, each with its own presence and original text.

The pool's `compressed()` and `deduplicated()` read the reported use of each
feature from the legacy properties deprecated in v1.6.0. The separate
`compression_enabled()` and `deduplication_enabled()` read the pool's enable
flags. Each accessor distinguishes true, false, null and an absent property.
The demo shows different values for use and enablement on the same pool.

`default_compression_behavior()` and `default_deduplication_behavior()` read
the defaults this pool reports for a newly allocated child volume or pool when
the corresponding setting is omitted. Each returns a `Field[Bool]` and can be
missing or null even when the pool reports its own use and enablement.

```sh
moon run examples/hardware --frozen --target native -- --storage-pool-types-demo
```

`pool.remaining_capacity_percent()` reads the integer reported on that
pool, independently of capacity bytes and the presence of metrics. Missing,
null and zero are distinct; it does not calculate a fallback, inspect backing
capacity sources, or check available storage.

池的剩余百分比按该池原报告读取，独立于容量字节和指标。未报告、null、零分别保留；
不推算、不查询容量来源或检查可用空间。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-pool-remaining-percentage)

`pool.capacity_sources()` gives that pool's inline provided-capacity
rows with exact bytes, and `capacity_sources_count()` gives the independently
reported source count. A service's pool and a system's pool with the same
local ID are not the same owner. Neither call follows provider links,
derives available space, or changes allocations.

池的容量来源内联行和原报告总数，按各自的池资源分别保留。即使短 ID 相同也不跨服务与子系统合并；
不访问提供方、不计算可用空间、不分配存储。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#storage-pool-inline-capacity-sources)

`pool.replication_enabled()` and
`pool.recoverable_capacity_source_count()` report separate values on the
same pool. Neither implies the replication state of an individual volume
or file system, and the replacement count is not the source list length
or the dedicated spare count. The reads do not change or test recovery.

池的复制开关与可作替换的容量来源数量分别按原报告读取，不推断卷或文件系统的复制状态，
不把当前来源或专用备盘数量当作替换数量，不实施恢复。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-pool-replication-and-replacement-count)

A computer system's storage subsystem can separately declare pools.
`storage.storage_pools_uri()` reports that subsystem's own collection URI
and `storage.storage_pools(client)` returns the same typed pool summaries.
This read does not consult the service-root collection, combine matching
short IDs, or follow pool relationships.

计算系统的存储子系统也可单独声明存储池。按子系统的集合读取同一类型的池摘要；
不向服务根回退、不按短 ID 合并，也不跟踪池内关联。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#compute-storage-pool-inventory)

`storage.metrics(client)` reads the declared storage subsystem's own
metrics. Its exact, separately reported current byte savings and optional
I/O counts, KiB and durations are not sums or substitutes for other
storage service, pool, volume, controller or drive readings.

`storage.metrics(client)` 只读取子系统自身的指标，分别保留当前节省的字节数与可选 I/O
统计，不把其他服务、池、卷、控制器或磁盘读数相加或替代。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#compute-storage-reported-metrics)

For an already selected pool, `pool.allocated_volumes_uri()` reports its own
`AllocatedVolumes` declaration, and `pool.allocated_volumes(client)` reads
the already allocated volumes it names. This is separate from the
service-wide volume collection. The reader retains each volume's full URI
and reports unreadable members without querying their drives or other links.
Missing or null declarations cause no request; nothing is allocated.

`pool.allocated_volumes(client)` 按该池明示的集合读取已有分配卷，不与服务级卷合集混用。
保留卷的完整 URI 和失败成员，不跟踪磁盘或其他关联，不执行卷分配。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#swordfish-pool-allocated-volumes)

`pool.metrics(client)` reads the selected pool's declared metrics, preferring
an already expanded response once before obtaining the linked resource.
The typed view keeps lifetime correctable/uncorrectable read and write errors
separate from the current reported compression, deduplication and
thin-provisioning byte savings. These are observations, not rates or sums.
The pool's `consistency_check_error_count()` and `rebuild_error_count()` read its
reported lifetime errors. Its `state_change_count()` counts changes to the
pool's `Status.State`. The storage subsystem's `StorageMetrics::state_change_count()`
reads the subsystem's own state changes. These accessors preserve zero, explicit
null and omission. Preserve the original JSON integer tokens for large counts.

Use `pool.embedded_io_statistics()` or `service.embedded_io_statistics()` to
read the older `IOStatistics` object on the selected record. StoragePool
deprecated this property in v1.9.0 and StorageService in v1.7.0. For a
separately saved StoragePoolMetrics or StorageServiceMetrics record, call
its `io_statistics()` accessor. The example prints each source's reported
read request count. The SDK also preserves reported KiB totals and duration
strings, including fractional seconds.

```sh
moon run examples/hardware --frozen --target native -- --storage-metrics-demo
```

`metrics.io_statistics()` reads the
reported nested I/O totals since the last reset or wrap, preserving KiB units,
integer request counts and unmodified duration strings. It decodes separately
from the savings and errors; a malformed nested object does not hide those
readings. Neither view consults deprecated pool-level statistics, calculates
throughput or invokes a reset.

`pool.metrics(client)` 只读取该池明示的指标；有内联结果时先用一次，再读取其声明链接。
池自身的一致性检查错误、重建错误和状态变化次数分别读取。存储子系统的状态变化次数取自它自己的指标记录。
分别报告读写可纠正、不可纠正的累计错误，以及当前压缩、去重和精简配置各自节省的字节数，
不计算差值、速率或总和。可从同一指标资源另读累计请求量、KiB 和时长原文，
内嵌统计出错不影响已报告的节省量和错误数。不读取旧池级统计补值，不执行重置。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#swordfish-pool-reported-metrics) · [I/O 统计对照](gofish/PUBLIC-EVIDENCE.md#swordfish-pool-io-statistics)

A volume's `class_of_service_uri()` reads its own
`Links.ClassOfService`. An explicit `volume.class_of_service(client)`
reads just the declared summary, keeps the reported version text,
and retains a missing target's 404. It does not consult a provided
pool, assign classes, or read protection/security policy details.

卷只使用自己的服务级别声明；显式读取只取摘要，保留原版本和目标 404。
不读取池的替代策略、不更改级别、不展开保护或安全详情。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#volume-declared-class-of-service)

`volume.providing_storage_pool_uri()` reports the volume's
`Links.ProvidingStoragePool` declaration, independently of capacity
rows and reverse allocation lists. The offline snapshot shows the
declaration without requesting the target. When asked explicitly,
`volume.providing_storage_pool(client)` reads just that pool summary;
a missing target reports its 404 rather than selecting a substitute.

卷关联的提供池只取 `Links.ProvidingStoragePool` 声明，不反查分配列表或容量来源。
快照只显示地址；显式读取才访问这个池，目标 404 不替换。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#volume-declared-providing-storage-pool)

Call `volume.allocated_pools(client)` to list the pools allocated **from**
this volume. It follows the volume's top-level `AllocatedPools` collection.
The returned `TypedCollection[StoragePool]` keeps readable pool summaries
in declaration order and identifies failed pages or members by URI. Reading
each pool's own allocations requires a separate call.

用 `volume.allocated_pools(client)` 可列出**从该卷分配出去的池**。
要查为该卷提供容量的池，请使用前述 `volume.providing_storage_pool(client)`。
[合成归档与固定版本对照](gofish/PUBLIC-EVIDENCE.md#pools-allocated-from-a-volume)

Use `drive.locations()` for the legacy `Location` array and
`drive.physical_location()` for the singular `PhysicalLocation` object.
Both return `StorageLocation` records with the service label and part location
context reported on the drive. The controller's existing `StorageControllerLocation`
type name remains available.
Each accessor reads one declaration. With only legacy rows in the saved drive,
`physical_location()` returns `Missing`, even when its chassis has a label.
[旧位置数组、新位置对象与合成对照](gofish/PUBLIC-EVIDENCE.md#reported-drive-locations)

Call `drive.identifiers()` on a parsed physical drive to read its own ordered
`VolumeIdentifier` rows. The [saved shelf](../tools/fixtures/chassis-drives.json)
contains drives B and A with the same NSID. Inventory keeps both drive URIs.
[磁盘标识及固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-drive-identifiers)

Call `volume.identifiers()` on an already parsed volume to read its inline
`Identifiers`. Each populated row pairs `durable_name` with its reported
`durable_name_format`. Both retain the original text, including case, leading
zeros and unknown formats. Rows remain in order, including duplicates and null
entries. Each volume retains its own URI even when identifiers match.

卷标识可离线读取。标识值和格式分别保留缺失、null 和空字符串；数组也区分未声明、
null 和空列表。相同标识可出现在不同卷上，读取器不会据此合并资产。
[合成数据与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-identifiers)

`volume.capacity_sources()` reports the selected volume's supplied
capacity-source rows and exact bytes. `capacity_sources_count()` reads its
separately reported total. The example preserves both service and
system volume scopes. It neither follows provider links nor substitutes
source-row bytes for the volume's own capacity or drive membership.

逻辑卷的容量来源以该卷的内联行和独立总数为准，服务层和系统层分别显示。
不额外访问提供方，不用来源字节替代卷容量或磁盘成员关系。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#volume-inline-capacity-sources)

Volume replication reports the volume's own flag and count, its object
references in `replica_target_uris()`, and the separately declared remote
strings in `remote_replica_target_uris()`. Joins, state inference and target
requests are not performed. Remote references preserve reported order and
null entries; observing a target never enables replication.

卷的复制开关、报告数量、目标对象引用、远端文本列表分别读取。保留远端列表的顺序和 null，
不合并、推断开关、访问目标或开启复制。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-replica-targets)

Call `volume.replica_info()` on a saved volume to read its reported role and
current state. The SDK keeps the original text for each field, including a
legacy `ReplicaRole`. An archive containing only a requested state or a copy
percentage leaves the current state missing.

`volume.replica_info()` 离线读取卷声明的复制角色和当前状态，分别保留缺失、null 和原始文本。
当清单只给出期望状态或进度时，当前状态仍为缺失。读取过程不访问复制对端。
[固定版本对照与复现命令](gofish/PUBLIC-EVIDENCE.md#reported-volume-replica-role-and-state)

Call `volume.client_endpoint_uris()` to inspect the ordered URIs in
`Links.ClientEndpoints`. With a saved inventory, `volume.client_endpoints(client)`
returns the captured `Endpoint` records, including their identity and reported
protocol. Check `failures` alongside `items` for URIs missing from the archive.

卷的客户端端点取自 `Links.ClientEndpoints`。声明缺失、null 和空数组可以分别查看；
读取只到端点记录为止，不访问端点的对端，也不从卷连接记录反推成员。
[保存清单与固定 GoFish 对照](gofish/PUBLIC-EVIDENCE.md#declared-volume-client-endpoints)

Use `volume.connection_uris()` to inspect the volume's top-level `Connections`
array. With a saved inventory, `volume.connections(client)` reads those
connection records in declaration order. Check `failures` for listed records
missing from the archive. Endpoint group URIs on a record remain references.

卷上的 `connection_uris()` 保留缺失、null 和空数组的区别。使用
`Client::from_inventory` 时，一跳读取只查询保存清单中的连接记录。
[卷连接记录的合成对照](gofish/PUBLIC-EVIDENCE.md#declared-volume-connection-records)

Inspect `volume.storage_group_uris()` to see a volume's own `Links.StorageGroups`
declaration. Call `volume.storage_groups(client)` to read those storage groups in
order. Each `StorageGroup` retains its reported identity and inline LUN mappings.
Check `failures` for unreadable group URIs.

卷的存储组仅取自卷自身的 `Links.StorageGroups`。未声明、null 和空数组均可区分，
也都不会触发组查询。组自己的卷清单或 LUN 映射不会为卷补出反向归属。
[双向声明、LUN 和逐项失败对照](gofish/PUBLIC-EVIDENCE.md#declared-volume-storage-groups)

Use `volume.consistency_groups(client)` to list the consistency groups declared
in a volume's `Links.ConsistencyGroups`. Each readable group exposes its identity
and reported `consistency_type` and `status`. Check `items` for groups in declaration order
and `failures` for unreadable member URIs. The read stops at each group.
`volume.consistency_group_uris()` inspects the original declaration without a GET.

卷的一致性组与存储访问组是两种独立关系。`consistency_group_uris()` 保留未声明、
null 和空数组的区别。读取时只访问卷直接列出的一致性组，不从组的卷清单反推归属。
[合成归档与固定版本对照](gofish/PUBLIC-EVIDENCE.md#volume-consistency-groups)

Read `group.status` for the group's reported `state`, `health` and
`health_rollup`. Each field keeps its own presence. The rollup comes from
the service even when the inventory captures only some member volumes.

`group.status` 读取组自身的运行状态、健康和汇总健康。缺少 `Status` 时返回
`Missing`，即使清单含有成员状态、复制状态或完成百分比。
[组状态的固定参考与复现命令](gofish/PUBLIC-EVIDENCE.md#reported-consistency-group-status)

Use `group.replica_info()` on a saved consistency group to read its own reported
role and current state. It returns the same `Field[VolumeReplicaInfo]` as a
volume. Members and replica peers can have different states.

`group.replica_info()` 只读取保存的一致性组自身报告的角色和当前状态，无需访问成员卷或复制对端。
[合成清单与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-consistency-group-replica-role-and-state)

On both groups and volumes, `percent_synced` is the reported integer percentage
and `sync_maintained` is the reported maintenance flag. A group's `Mixed`
state and 50 percent progress describe the group. A snapshot can report
`Synchronized` and `sync_maintained = false` at the same time.

组和卷的这两个字段分别保留缺失、null 和报告值。组进度直接取自保存清单；
不会据此给成员赋值，也不会把快照当前已同步解释为持续同步。
[固定 schema、GoFish 对照与复现命令](gofish/PUBLIC-EVIDENCE.md#reported-replica-progress-and-sync-maintenance)

In the shared replica view, `replica_type` describes the kind of copy,
`requested_state` records the last requested state, and `state` reports
the current state. For example, a `Mirror` group can be `Suspended` while
its requested state is `Synchronized`.

卷和组都从各自的保存清单读取这三个字段。快照可同时报告类型 `Snapshot`、
当前状态 `Synchronized`、期望状态 null；仅有期望状态时，当前状态仍为缺失。
[合成清单与固定参考对照](gofish/PUBLIC-EVIDENCE.md#reported-replica-type-and-requested-state)

To list the volumes in a consistency group, call `group.volumes(client)`.
It reads only the group's top-level `Volumes` array. The result retains readable
volumes in declaration order and records failures by URI. Use `group.volume_uris()`
to inspect the declaration without reading its members.

从一致性组盘点卷时，`volume_uris()` 区分未声明、null 和空数组。
`volumes(client)` 只走一跳；卷即使列出该组，也不会因此被补入组的结果。
[组到卷的合成对照](gofish/PUBLIC-EVIDENCE.md#volumes-declared-by-a-consistency-group)

On an ordinary volume, `volume.cache_volume_source(client)` follows its single
`Links.CacheVolumeSource` declaration. `volume.cache_data_volumes(client)`
reads the ordered `Links.CacheDataVolumes` members and reports failed members
by URI alongside the readable volumes. Each call stops at the returned volumes.

Use `cache_volume_source_uri()` and `cache_data_volume_uris()` to inspect
declarations without a GET. These retain missing, null and explicitly empty
values. When resolving an empty source link or reading an empty member list,
the result has no target or items.

普通卷可单独读取声明的缓存来源，也可按顺序读取声明的数据卷；单个成员不可读时仍保留其余卷。
两端分别以各自的 `Links` 为准，可先查看 URI 再决定是否读取。
[合成归档与固定版本对照](gofish/PUBLIC-EVIDENCE.md#declared-volume-cache-links)

Volume cache observations distinguish the reported read policy, write policy,
write state and write-hole protection policy. A reported policy is not a
guarantee about current protection or application durability. These reads
do not adjust caching, trigger consistency checks, or inspect journal media.

卷的读缓存策略、写缓存策略、当前写缓存状态与写洞防护策略独立报告；策略不等于实际保护或数据持久性。
不修改缓存、不触发一致性检查、不访问日志介质。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-cache-policies-and-state)

`volume.operation_observations()` reads the volume's inline declarations
about already-running work. It keeps the modern type, legacy name and
reported integer progress apart, without treating missing as idle or
using the old name as a new type. It does not trigger, cancel or poll
work, or visit associated registry or task links.

仅观察卷已报告的运行中操作；现代类型、旧名字与进度分别保留。未报告不等于空闲，
不启动、取消或轮询操作，不访问关联注册表或任务。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-operation-observations)

Volume geometry keeps the reported block size, maximum block size and
strip size in bytes separate from the existing optimum-I/O size. For a
striped array, the strip is the chunk on one member, not a stripe width
or an inferred value. No field is derived from the RAID level, member
drives, or another byte value. The existing optimum-I/O contract is unchanged.

卷的最小可寻址块、最大可寻址块、单成员条带块与最佳 I/O 大小分别显示原字节值，
不从 RAID 类型、盘成员或其他尺寸推算。原最佳 I/O 接口不变。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-block-and-strip-geometry)

From an already fetched volume resource, call
`resource.volume_capacity_bytes_exact()` for a nonnegative exact
`Int64` capacity. For archived JSON keep the original numeric tokens
(`preserve_number_repr=true`), especially at or above 2^53. This does
not change the existing typed volume or collection contract: a large
capacity can still cause that Double-based view to reject the item.

已取得的卷原资源可直接精确读取非负 Int64 容量；归档解析应保留数字原文，
尤其是 2^53 及以上。旧 Volume 与集合仍保持原 Double 契约，超出范围仍拒绝该项。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#offline-exact-volume-capacity)

`volume.nvme_namespace_info()` reads inline namespace metadata
only. The namespace ID is reported hexadecimal text, not a durable
global identifier or an inferred address. The modern type and old
`Type` are kept apart, and reported shareability does not grant access
or describe effective host permissions. No device or task is queried.

NVMe 命名空间 ID 保留原十六进制文本，只在所属子系统内有意义；现代类型和旧 `Type` 不互补。
共享标志只是元数据，不授权、连接或查询 NVMe 设备。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-nvme-namespace-metadata)

`volume.nvme_active_lba_format()` exposes the current namespace
`LBAFormat`'s reported data and metadata sizes separately. It does not
substitute the `LBAFormats` capability list, decode a legacy format hint
or infer the sizes from volume geometry. The call does not select or
format a namespace.

当前 LBA 格式仅取该卷的 `LBAFormat` 中所报数据与元数据字节数；
不用可选格式清单、旧格式代码或卷块大小补值，不选择格式或执行格式化。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-active-nvme-lba-format)

`volume.capacity_breakdown()` reports Data, Metadata and Snapshot
categories and the thin-provisioning flag independently of the
volume's raw `CapacityBytes`. `remaining_capacity_percent()` reads a
separate reported percent without calculating used or available space.
Neither read opens sources, pools or metrics to replace missing fields.

卷容量分类（数据、元数据、快照、精简配置状态）与容量大小和剩余百分比分别取原报告。
不计算或补齐，也不访问容量来源、池或指标。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-capacity-breakdown)

File systems, storage pools and volumes each expose their own reported
`low_space_warning_threshold_percents()`. Entry order, null entries,
duplicates and zero are retained. These are threshold observations, not
an alert result. No value is inherited, sorted or clamped; the calls
do not configure a warning, emit an event or subscribe to notifications.

文件系统、存储池和卷各自读取低空间阈值，保留原顺序、重复、null 与零。
不跨资源继承、不调整、不判断当前告警，也不发布或订阅事件。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-storage-low-space-thresholds)

`volume.encrypted()` and `volume.encryption_types()` report the
volume's separate encryption state and reported types. A type list
does not replace an absent or false flag or prove encryption.
Neither accessor reads keys, credentials or protected volume contents,
and neither changes encryption.

卷加密状态与类型分别按原报告读取，类型不替代状态，也不证明实际加密。
不访问密钥、凭据或卷内容，不更改加密。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-encryption-metadata)

`volume.ana_group_id()` returns the numeric value from that
volume's `ALUA.ANAGroupId` only. It remains scoped to the volume's
report; the call does not match a global group, infer an access state
or visit another resource.

卷的 ANA 组 ID 只取该卷 `ALUA.ANAGroupId` 的数值，不用作全局关联键，不推断路径状态或访问其他资源。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-ana-group-id)

`volume.nvme_namespace_features()` reads the five optional feature
flags on the namespace's own inline `NamespaceFeatures`. Support for
thin provisioning does not imply that it is configured. A similarly
named field elsewhere is not a fallback. These reads do not change
features, optimize I/O or access a namespace.

NVMe 命名空间五个功能支持标志只取自该对象，精简配置支持不代表启用，不以其他同名属性补值。
不更改功能、调整 I/O 或访问命名空间。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-volume-nvme-namespace-feature-flags)

`volume.nvme_lba_format_report()` separately reports the
`FormattedLBASize` code, `NumberLBAFormats` scalar and ordered
`LBAFormatsSupported` text. It neither decodes the code to bytes,
derives the number from the list, selects a format or assumes any
supported format is active. Use the separate active-format accessor
for current reported byte sizes.

格式代码、报告数量与支持格式文本分别保留，不解码为字节、不从列表推算、不选格式；
当前格式字节数仍从独立接口读取。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-nvme-lba-format-options)

`volume.metrics(client)` reads the selected logical volume's declared
metrics independently of any pool, controller or drive. It exposes reported
lifetime I/O errors, current saved bytes and optional nested I/O totals as
separate readings. The accessor never replaces these with deprecated
volume-level statistics or performs an operation on the volume.

`volume.metrics(client)` 读取逻辑卷本身明示的指标，独立于存储池、控制器和磁盘。
累计错误数、当前节省的字节数和累计 I/O 各自保留，不用旧卷级统计补值，不执行卷操作。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#swordfish-volume-reported-metrics)

On saved `VolumeMetrics`, `consistency_check_count()` counts completed checks,
`consistency_check_error_count()` counts check errors and `rebuild_error_count()`
counts rebuild errors over the lifetime of the volume. `state_change_count()`
counts changes to the volume's `Status.State`. Each accessor reads its own
integer and distinguishes an omitted field, explicit null and zero. For large
counts, preserve the original integer tokens when parsing the archive JSON.

```sh
moon run examples/hardware --frozen --target native -- --volume-metrics-demo
```

`client.list_message_registry_files(root)` reads the advertised registry
locator resources. The registry name and version text, languages and
colocated, publication and archive locations are shown without selecting a
locale or opening a registry. A locator does not imply that its file exists
or that a registry message matches a log entry. The reader never downloads
a local or published file, opens an archive or parses its contents.

`list_message_registry_files(root)` 按服务声明读取定位记录，保留注册表名称和版本原文、语言及本地、
公开、归档位置，不猜测语言、不匹配日志、不下载或解析文件。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#service-root-registry-locator-metadata)

A service-wide thermal equipment summary can be obtained with
`client.thermal_equipment(root)` when the service root declares it.
This reports equipment health and the declared cooling-loop redundancy
groups. Group health is distinct from equipment status. Member links
remain in declared order and are not requests; an inventory read does
not verify the group's redundancy or fetch its cooling loops.

服务根明确声明时，`thermal_equipment(root)` 可读整套热管理设备的状态和冷却回路冗余组。
组状态与设备状态分开，保留成员声明顺序，不自动访问回路或推断冗余是否生效。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-equipment-summary)

Call `equipment.cooling_loops(client)` separately to inventory the advertised
cooling loops. Readable loops stay in service order across pages and failures
keep their URIs. The view reports the loop type, named equipment, coolant level
and quality, status and rated flow and pressure. A rating is not a measured
value. Equipment names are not treated as links. Cooling-manager addresses,
connectors, sensor sources and control properties are not followed by this read.
Use `supply_equipment_name_entries()` and `consuming_equipment_name_entries()`
to distinguish null name slots from empty strings. The string-array fields
keep their existing types and project a null slot to an empty string like GoFish.

For a saved cooling loop, `user_label()` returns its user-assigned label and
`location_indicator_active()` returns its reported physical indicator state. The archive
example prints the resource name separately. An empty label and an inactive indicator
remain distinct from omitted properties and explicit nulls.

```sh
moon run examples/hardware --frozen --target native -- --cooling-loop-asset-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/ThermalEquipment/CoolingLoops/L1
```

回路盘点示例分别显示资源名称、用户标签和定位指示灯的上报状态。只读取选定的归档记录。

`equipment.cooling_loops(client)` 单独读取设备声明的冷却回路；保留分页顺序及失败 URI。
额定流量、压力不是实测值，液位状况、冷却液质量与回路状态分别读取。不会根据设备名称
猜测资源，也不会自动访问管理器、接头、传感器或控制接口。
带 `_name_entries()` 的方法保留名称数组中的 `null`，与空字符串区分；原字符串数组字段类型不变。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-equipment-cooling-loop-inventory)

Use `cooling.primary_coolant_connectors(client)` and
`cooling.secondary_coolant_connectors(client)` to read the two sides
independently. Neither call substitutes the other collection. Keep readings
identified by resource URI: distinct connectors can report the same local ID.
The readers follow only that side's declared collection and members, not the
manager application or measurement sources.

主侧、次侧接头清单分别读取，不互相补值。两侧的接头可以有相同的本地 ID，按资源 URI 区分。
只读取声明的清单与成员，不访问管理器或测量来源。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#cooling-loop-connector-sides)

Each coolant connector can declare connected chassis, a cooling loop, and
a cooling unit. The `connected_*_link(s)()` accessors inspect only those
declarations. This does not infer direction, use `CoolingLoopName` as a
URI, or visit the manager. The matching `connected_*` read methods fetch
typed resources only on explicit calls and do not follow further peers.

接头对端的机箱、冷却回路与冷却单元按各自声明查看。名称不当作 URI，不访问管理器，不推断
流向；只有显式调用对应读取方法才访问已声明对端，不递归。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#coolant-connector-peer-declarations)

The service-level `cdus(client)`, `heat_exchangers(client)`,
`immersion_units(client)`, and `rpus(client)` read each advertised cooling-unit
collection independently. A unit's reported type is not inferred from its
collection. Cooling capacity and maximum heat lost to air remain separate
integer watt ratings, not measured heat or power. A readable unit does not
trigger reads of its component resources or any configuration action.

服务级热管理清单分别读取 CDU、换热器、浸没式冷却单元和储液泵组。清单类别不代替资源自身
声明的类型，额定制冷量与额定对空气散热量是两个独立的瓦数，不视为实测值。不自动访问部件或配置。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#thermal-equipment-cooling-unit-categories)

Call `unit.assembly(client)`, `unit.environment_metrics(client)`, and
`unit.leak_detection(client)` separately for the unit's advertised records.
The unit's leak group health and summary health are reported independently.
These reads do not substitute chassis metrics or access part images,
sensor and detector sources, or configuration endpoints.

单元的部件清单、环境指标、检漏摘要按自身声明单独读取，不借用机箱数据。摘要和组健康状态分别
保留，不访问部件图片、传感器或检漏器源资源，也不执行配置操作。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#cooling-unit-declared-singletons)

Cooling units also expose independent `filters(client)`, `pumps(client)`,
`primary_coolant_connectors(client)`, and `secondary_coolant_connectors(client)`
collection reads. A missing component link is not derived from another owner,
and a failed member does not hide readable members or another collection.
Reported speed, ratings and flow stay attached to their declared member URI.

冷却单元可分别盘点滤芯、泵、主侧接头和次侧接头。未声明的入口不猜测，单个部件读取失败
不影响已读部件或其他清单；转速、额定值、流量以部件资源 URI 区分。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#cooling-unit-component-collections)

The `CoolingUnit` redundancy accessors report cooling-unit, connector, filter
and pump groups separately from the component lists. They expose declared
member URIs and group health without following members, comparing local IDs,
calculating available capacity, or testing failover.

冷却单元、接头、滤芯和泵的冗余组分别查看，保留声明的成员 URI 与组健康状态。不访问成员，
也不按本地 ID 合并、计算可用容量或测试切换。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#cooling-unit-redundancy-declarations)

`unit.reservoirs(client)` lists advertised storage vessels and their own
reported fluid level, level status, pressure and health. Rated capacity in
liters is separate from measured fill percent; no fluid volume is inferred.
The reader does not fetch the excerpt sources, reservoir part catalog or filters.

`unit.reservoirs(client)` 按声明读取储液容器。容量、实测液位百分比、液位状况、压力和设备
健康分别保留，不推算现存液量，也不自动读取传感器、部件清单或滤芯。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#cooling-unit-reservoir-inventory)

`reservoir.assembly(client)` and `reservoir.filters(client)` independently
read the vessel's declared catalog and filters. An expanded catalog can be
used on first read without a request. These records are not inherited from
the cooling unit. Part-image and filter-sensor URIs are metadata only.

储液容器的部件清单与滤芯分别按其自身声明读取，不继承上层冷却单元的记录，不请求部件图片
或滤芯传感器。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reservoir-declared-components)

Use `chassis.cooling_unit_links()` or `unit.chassis_links()` to inspect
physical containment declarations without requests. These declarations are
not assumed to be symmetric or equivalent to `Links.CooledBy`. The offline
example matches full unit URIs against cooling equipment already read and
distinguishes an unsuccessful read from a URI outside that inventory. Call
`chassis.cooling_units(client)` or `unit.chassis(client)` only to explicitly
read the resources declared in that direction.

按声明读取机箱与冷却单元的物理归属，不假定双向一致，不等同于“由谁冷却”。离线示例只按
完整 URI 匹配已读清单，区分读取失败、未在本次清单中的对象，不为匹配额外访问资源。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#cooling-unit-containment)

For physical containment, call `system.chassis_links()` on each system from
`list_systems(root)`. It reads the declared `Links.Chassis` URIs from that
system's response. Match those URIs against `chassis.resource.uri` from one
`list_chassis(root)` result. Several systems can declare the same chassis.
An unreadable chassis keeps its declared URI and can be looked up in `failures`.
Missing, null and empty declarations preserve their respective `Field` values.

仓外示例按声明 URI 标出每个机箱对应的系统。共享机箱列出两台主机，供电和散热信息
只盘点一次。系统未声明机箱时，归属保持未知。
[双系统与共享机箱对照](gofish/PUBLIC-EVIDENCE.md#physical-chassis-by-system)

`processor.metrics(client)` reads the processor's explicit metrics link.
Operating speed and legacy average frequency remain independent of the CPU's
maximum speed; the legacy reading is not substituted if the modern one is absent.
Thermal headroom is not current temperature, and power- and thermal-limit
durations retain their reported strings. Core and other error counters are
exact signed 64-bit values. Per-core, cache and PCIe-error details remain raw;
the reader does not follow the voltage excerpt's source or clear any counters.

`processor.metrics(client)` 区分实测运行频率、旧版平均频率与最大频率，不做自动补值。
降频温度余量不是当前温度；功耗和温度限制引起的降频时长各自保留，不清除计数。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#processor-observations)

For a slot-by-slot memory inventory, call `system.system_info().memory(client)`
on the ComputerSystem resource. `items` contains readable DIMMs in service
order. Each unreadable member has its own URI in `failures`. If a continuation
page fails, `failures` also contains the initial Memory collection URI. The
reader still processes members declared on earlier pages. Slots on pages it
could not reach remain unknown. The strict `client.memory(system)` reads the
pages first and stops at the first page or member error. Each DIMM reports its
device locator, capacity in MiB, operating speed and health. The method follows
the declared Memory collection and its pagination links. An unadvertised
collection requires zero GETs, and an advertised empty collection requires
only the collection page. [ComputerSystem v1.27.0](https://redfish.dmtf.org/schemas/v1/ComputerSystem.v1_27_0.json)

按插槽盘点内存时，`system.system_info().memory(client)` 在某块 DIMM 读取失败后仍保留
其他已读插槽的容量、速率和健康信息。`failures` 逐项记录读取失败的 DIMM URI。
如果后续页读取失败，该表还会记录 Memory 集合的起始 URI；读取器继续处理此前页面
已声明的成员，尚未枚举到的插槽状态未知。严格入口 `client.memory(system)` 先读取分页，
遇到首个页面或成员错误即停止。[两页内存清单的离线验收](gofish/PUBLIC-EVIDENCE.md#offline-system-memory-inventory) · [三页清单的回归测试](../system_memory_pagination_wbtest.mbt)

The ordinary `TypedCollection` and its failure keys are unchanged. To see
where page traversal stopped, use `system.memory_with_page_diagnostic(client)`
or, with a known collection URI and decoder, use
`client.get_collection_objects_with_page_diagnostic(path, decode)`. Both return
the same partial result plus an optional `CollectionPageDiagnostic`. Its
`page_number` is one-based and its `path` is a bounded origin-relative path
without a query (or absent for an invalid or oversized pathname). Its `reason`
retains only the error category or HTTP status; it contains no response text.
A page limit can stop traversal at the next page before any request. A member
failure or operation-wide timeout alone does not produce a page diagnostic.
Callers can pass `require_members_array=true` to that generic entry point to
require an explicit Members array on each fetched page. The default retains
the original behavior; the option is not broader Redfish schema validation.

The omitted query can contain an opaque cursor. If you retained the complete,
unchanged input map to `Client::from_inventory`, follow its declared links
locally to recover an exact missing continuation. A partial archive alone does
not establish that a BMC returned HTTP 404.
[Runnable snapshot example](../examples/inventory_snapshot/continuation_wbtest.mbt)

普通 `TypedCollection` 和失败键保持不变。需要定位枚举中断时，调用
`system.memory_with_page_diagnostic(client)`，或针对已知集合地址和解码器调用
`client.get_collection_objects_with_page_diagnostic(path, decode)`。两者返回同一部分
结果及可选页码（从 1 开始）、不带查询参数的同源路径和有限错误类别；不增加请求、不会
输出游标或响应正文。页数上限可能在请求下一页之前中断。成员失败或无法归因的整体超时
不算页面诊断。若保留创建内存客户端时的完整未修改输入，可离线追踪原始续页地址；
仅有部分归档不能证明 BMC 返回过 404。

```sh
moon test examples/inventory_snapshot/continuation_wbtest.mbt --frozen --target native --deny-warn
```

Each collection method shares the existing total-byte, unique-member, per-page and
operation-time budgets across its collection pages and member GETs. Each single linked
resource also obeys total-byte and operation-time budgets. Per-request timeout/body
limits, TLS verification and same-origin Redfish paths still apply. Budgets are per
method call, not for an application's entire multi-resource inventory. Embedded
Thermal/Power arrays are bounded by the response body limit, not `max_members`.

每个集合调用在分页和成员 GET 间共享既有累计字节、唯一成员数、页数和操作总时限。
单链接资源也遵守累计字节及操作时限；单请求时限、正文上限、TLS 和同源路径规则保持有效。
这些预算按方法调用计算，不覆盖应用自行串联的整次全资产扫描。嵌入数组受正文大小限制，
不使用集合成员数上限。

The modern subset includes Sensors, Fan SpeedPercent, declared fan and power supply
redundancy groups, and PowerSupply asset/capacity/status fields. The typed
ThermalMetrics and PowerSupplyMetrics readers cover the reported measurements
listed above. Fields outside those summaries remain available through raw
resources and validated `get()` links.

现代资源子集包含 Sensor、Fan 速度百分比、声明的风扇与电源冗余组及 PowerSupply 资产/容量/状态。
ThermalMetrics 和 PowerSupplyMetrics 提供上文列出的类型化读数；摘要之外的字段仍可从
原始资源或由安全链接经 `get()` 读取。

For each readable memory module, `memory.metrics(client)` reads its advertised
measurements. `CurrentPeriod` and `LifeTime` counters stay separate; an absent
period is not a zero. Keep indeterminate errors separate from confirmed module
ECC errors. Indeterminate observations can appear on multiple modules, so a
host-level total cannot be calculated by summing these results. The field
`operating_speed_reported` keeps the number from Redfish `OperatingSpeedMHz`;
the protocol allows MHz or MT/s depending on the technology. The SDK does not
guess or convert the unit. It does not clear counts; alarms and CXL details
remain in the original JSON.

`memory.metrics(client)` 只读单个内存模块已声明的指标。当前周期与全生命周期的计数分开，
缺失不作零；来源不明的错误可能在多个模块中重复，不能相加推断主机总次数。
运行速率保留设备上报值，按技术可能表示 MHz 或 MT/s，不自动换算。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#module-memory-counters)

## Runnable example / 可运行示例

```sh
# Safe offline default; synthetic data only / 默认离线，只有合成数据
moon run examples/hardware --target native

# Subsystem and coolant connector group status from a saved chassis
moon run examples/hardware --frozen --target native -- --thermal-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack

# Read this chassis's reported ASHRAE class, thermal path and parent-management flag
moon run examples/hardware --frozen --target native -- --thermal-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/sled-demo --chassis-only

# Read the specified loop, unit and optional connector from one saved archive
moon run examples/hardware --frozen --target native -- --coolant-archive \
  tools/fixtures/power-cooling-locations.json \
  /redfish/v1/ThermalEquipment/CoolingLoops/L1 /redfish/v1/ThermalEquipment/CDUs/U1 \
  /redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B

# Read the selected supply's input current, voltage, power and energy by conductor or pair
moon run examples/hardware --frozen --target native -- --power-input-archive \
  tools/fixtures/power-cooling-locations.json phases /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2

# Compare output rails with the selected supply's saved Metrics record
moon run examples/hardware --frozen --target native -- --power-rails-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2

# Read embedded supplies on a saved Power resource, or one standalone supply
moon run examples/hardware --frozen --target native -- --power-input-archive \
  tools/fixtures/power-cooling-locations.json legacy /redfish/v1/Chassis/rack/Power
moon run examples/hardware --frozen --target native -- --power-input-archive \
  tools/fixtures/power-cooling-locations.json modern /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2

# Read the declared single-line output category on the modular rectifier
moon run examples/hardware --frozen --target native -- --power-input-archive \
  tools/fixtures/power-cooling-locations.json modern /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/rectifier

# Show the selected saved cooling unit's asset tag and service location
moon run examples/hardware --frozen --target native -- --cooling-unit-asset-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/ThermalEquipment/CDUs/U1

# Show the selected saved connector's identity, including its serial number
moon run examples/hardware --frozen --target native -- --connector-identity-archive \
  tools/fixtures/power-cooling-locations.json \
  /redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B

# Only for an authorized target / 仅限已授权目标
moon run examples/hardware --target native -- https://authorized-bmc.example.invalid
```

`ChassisInfo::thermal_profile()` reads three fields on the selected chassis. The saved sled reports ASHRAE class `A3`, thermal direction `FrontToBack` and `false` for `ThermalManagedByParent`. The `--chassis-only` option displays those declarations directly from the archive. Unknown names, explicit nulls and omitted fields remain distinguishable.

After `client.thermal_subsystem(chassis)` returns a resource, call `resource.thermal_subsystem()` on its saved body. The view exposes `status` and ordered `coolant_connector_redundancy` groups. Each group has its own status and declared member URIs. The archive example reports the number of declared members even when their bodies were never captured. [Fixed reference and fixture](gofish/PUBLIC-EVIDENCE.md#thermal-subsystem-health-and-coolant-connector-groups)

The archive example also prints `fans_full_speed_override_enable()` as the subsystem's reported configuration. The labels `true` and `false` mean the saved override was enabled and disabled, respectively. Omitted and explicit null values keep their own labels. Actual speed and health have separate readings. [Override comparison](gofish/PUBLIC-EVIDENCE.md#reported-fan-full-speed-override)

`CoolingLoop::coolant()`, `CoolingUnit::coolant()` and `CoolantConnector::coolant()` each return `Field[Coolant]` from the selected record. Omit the final connector URI for the original two-record output. The example reads only the archive keys supplied on the command line. The archive example prints the reported fluid type, additive name and percentage by volume, and separate used and rated service hours for each owner. It also prints density in kg/m³, specific heat capacity in kJ/(kg·K), and the reported service date with its original spelling and UTC offset. [Reported coolant comparison](gofish/PUBLIC-EVIDENCE.md#reported-loop-and-unit-coolant)

On an embedded `Power.PowerSupplies[]` member, `related_item_count()` and
`redundancy_count()` return the server's own count annotations as nullable,
presence-aware `Int64` values. The legacy power input demo prints both alongside
each member. It reads the counts directly even when the saved arrays contain
fewer links. Missing annotations stay missing, and the counts give no health
assessment. The archive loader preserves integer tokens above 2^53.

The power input example reads only the specified archive entry. Both forms report `power_supply_type`. Embedded members report their supported `line_input_voltage_type` and numeric `line_input_voltage` in volts. Standalone supplies report their detected `input_nominal_voltage_type`. Use `legacy_input_ranges()` on an embedded member for its input type, voltage limits (V), frequency limits (Hz) and rated output (W). Use `modern_input_ranges()` on a standalone supply for its declared nominal voltage categories and rated capacities (W). Both return rows in declaration order and distinguish an omitted list, an explicit null and an empty list. The accessor for the other resource form returns `Missing`. On an embedded supply, `power_input_watts()`, `power_output_watts()` and `efficiency_percent()` read the reported measurements independently. The example labels `last_power_output_watts` as average output and `power_capacity_watts` as rated capacity. Standalone supplies have a separate `PowerSupplyMetrics` resource. [Fixed schema and fixture comparison](gofish/PUBLIC-EVIDENCE.md#reported-power-supply-input)

In modern input mode, `line_input_status()` reads the incoming line's condition. The detected input category, `output_nominal_voltage_type()` for a single infrastructure output, and the count of declared output rails have separate labels. [Line property comparison](gofish/PUBLIC-EVIDENCE.md#standalone-power-supply-line-properties)

The `--power-rails-archive` mode reads the selected PSU's `output_rails()` and its own advertised Metrics record from the archive. It prints the actual lengths of the description, current, power and voltage arrays. Each output row uses the same zero-based index across all four arrays, through the longest one. An unmatched slot displays `no entry`; an unavailable excerpt displays `null excerpt`. The total comes from the PSU's reported `OutputPowerWatts.Reading`. [Rail index comparison](gofish/PUBLIC-EVIDENCE.md#power-supply-output-rail-indices)

For a standalone supply, `efficiency_ratings()` returns its declared load and rated efficiency percentages as paired rows. The modern archive example prints each row in the order recorded. Omitted, null and empty tables have separate output labels. [Rating point comparison](gofish/PUBLIC-EVIDENCE.md#declared-power-supply-efficiency-ratings)

The power input example displays `part_number` and `spare_part_number` on both supply forms. Its modern mode also displays `hardware_version()` from `Version`. All three use the vendor's original text. The same example prints each selected supply's `firmware_version` verbatim as a quoted string and labels `hot_pluggable` as a reported capability. The SDK preserves explicit false, absent and null capability values separately. [Firmware and capability comparison](gofish/PUBLIC-EVIDENCE.md#power-supply-firmware-and-hot-plug-capability)

The `--cooling-unit-asset-archive` mode reads the selected unit's `asset_tag` and `location()`. It displays `Location.PartLocation.ServiceLabel` and `Location.PartLocationContext` independently when the unit reports a location object. An omitted or null location keeps its own output state. The same mode displays `production_date()` with its original fractional seconds and UTC offset, `hardware_version()` from `Version`, the separate `firmware_version` field and `user_label()`. An explicitly empty label prints as `""`, an omitted label as `missing` and an explicit null as `null`. [Cooling unit comparison](gofish/PUBLIC-EVIDENCE.md#thermal-equipment-cooling-unit-categories)

The explicit `--connector-identity-archive` mode prints the selected connector's manufacturer, model, part number, spare part number, serial number, SKU and reported location indicator state. Quoted strings retain leading zeroes and empty text. Omitted and null properties appear as `missing` and `null`.

When a connector is selected, its pressure (kPa) and temperature (°C) rows show the supply reading, return reading and device-reported delta. Each value comes from the connector's own sensor excerpt. `reading missing` and `reading null` identify a present excerpt with an omitted or null `Reading`. The flow row shows measured and rated L/min. The pressure ratings row shows the kPa at which the rated flow applies and the connector's rated maximum kPa. [Connector fixture and fixed comparison](gofish/PUBLIC-EVIDENCE.md#thermal-coolant-connectors)

The offline default displays the synthetic thermal reading and two systems. It shows
physical and logical processor counts, total and enabled cores per processor, and
volatile and persistent memory in GiB. Unreported fields appear as `missing` or `null`
according to the typed view.

默认离线运行会显示合成温度读数与两个系统。清单分别展示物理和逻辑处理器数量、每个处理器的
总核数和启用核数，以及以 GiB 计的易失性和持久内存。未报告字段按类型化视图显示为
`missing` 或 `null`。

The synthetic network inventory looks up each port's advertised
`Links.EthernetInterfaces` URI in memory. Port 1 lists interfaces 2 and 1 in
that order with an unavailable URI between them. The output retains both
interfaces and reports the unavailable URI separately. It displays MTU in
bytes, interface speed in Mbps, and port speed in Gbps. The other ports show
`LinkDown` with zero speed and unreported values as `missing` or `null`.

合成网络清单在内存中按各端口公布的 `Links.EthernetInterfaces` URI 查找网卡。端口 1
按顺序关联接口 2 和接口 1，中间有一个不可用 URI。输出保留两个可读接口，并单独报告
不可用项。网卡 MTU 以字节计，网卡速率以 Mbps 计，端口速率以 Gbps 计。其余端口展示
`LinkDown` 与零速率，以及显示为 `missing` 或 `null` 的未报告值。

Without credentials, the HTTPS example reads anonymously. If authentication is needed,
provide both `REDFISH_USERNAME` and `REDFISH_PASSWORD` through a trusted launcher and,
optionally, `REDFISH_CA_FILE`. It uses `with_session`; failed cleanup remains an error.
It prints counts and missing/null states only, never serial numbers, UUIDs or raw JSON.
The example follows both advertised legacy and modern links; it does not infer that
one replaces the other. A denied advertised link stops the example rather than hiding
an incomplete inventory. Protect the launching environment and do not commit `.env`.

未提供凭据时匿名 HTTPS 读取；需要认证时由可信启动器提供两个凭据变量及可选 CA 文件。
使用 with_session，清理失败仍报错。示例只输出数量和缺失状态，不输出序列号、UUID 或
原始 JSON。新旧链接都被显式读取，不推断替代关系；已声明链接被拒绝时直接失败，避免
隐藏不完整清单。启动环境需要保护，不提交 .env。

### CPU and DIMM inventory / 整机 CPU 与内存清单

Fetch the service root with `client.service_root()`. Call
`client.list_systems(root)` to get readable `SystemInfo` items in service order
and errors keyed by URI. For strict discovery, `client.systems()` returns
resources that can be decoded with `resource.system_info()`.
[Offline system discovery](gofish/PUBLIC-EVIDENCE.md#offline-service-root-system-discovery)

For each system, call `system.processors(client)` and `system.memory(client)`.
Inspect the `items` and `failures` from each call separately. A missing processor or
DIMM leaves the other inventory available. `client.processors(resource)` and
`client.memory(resource)` provide strict traversal and stop on a failed member.

Call `system.memory_domains(client)` to read the system's declared
`MemoryDomains` collection. Each readable domain provides its resource identity
and its own `memory_size_mib`. The method preserves page and member order and
returns failures by URI. System DIMMs and child memory chunks are outside this
read. [Memory domain comparison](gofish/PUBLIC-EVIDENCE.md#system-memory-domains)

To inspect one domain's chunks, call `domain.memory_chunks(client)`. Read
`chunk.size_mib` for the chunk's reported `MemoryChunkSizeMiB` and
`result.failures` for member errors. A domain total or an interleave set size
cannot supply a missing chunk size. [Chunk comparison](gofish/PUBLIC-EVIDENCE.md#memory-chunks-declared-by-a-domain)

Use `domain.status` and `chunk.status` to inspect each record's reported
`State`, `Health` and `HealthRollup`. A domain and its readable chunks can
report different states. A missing chunk status stays missing even when its
domain reports a rollup. [Domain and chunk status comparison](gofish/PUBLIC-EVIDENCE.md#reported-memory-domain-and-chunk-status)

Read `domain.allows_mirroring()` and `domain.allows_sparing()` for the domain's
capabilities. Read `chunk.is_mirror_enabled()` and `chunk.is_spare()` for the
flags reported by an existing chunk. An omitted chunk flag stays `Missing`
even when the domain supports that capability.
[Domain and chunk flag comparison](gofish/PUBLIC-EVIDENCE.md#memory-domain-capabilities-and-chunk-flags)

Read `chunk.media_location()` for the location string reported by that chunk.
It preserves `Local`, `Remote`, `Mixed` and other reported strings verbatim.
A chunk with DIMM references can still have an unreported media location.
[Media location comparison](gofish/PUBLIC-EVIDENCE.md#reported-memory-chunk-media-location)

Use `chunk.interleave_sets()` to inspect the saved entries in declaration order.
Each entry exposes `memory_uri` from `Memory.@odata.id` and `size_mib` from
that region's `SizeMiB`. Reading the entries requires no client and performs
no DIMM requests. The chunk's own `size_mib` remains independently available.
[Interleave entry comparison](gofish/PUBLIC-EVIDENCE.md#saved-memory-chunk-interleave-entries)

Run the [offline memory inventory example](../examples/memory_domains/main.mbt) from the repository root.

```sh
moon run examples/memory_domains --frozen --target native -- \
  tools/fixtures/system-memory-domains.json /redfish/v1/Systems/host
```

The [saved system](../tools/fixtures/system-memory-domains.json) declares domains B (65536 MiB) and A (0 MiB). B's `low` chunk shows `size=not reported`. Its two interleave entries report region sizes of 2048 and 1024 MiB. The example prints their DIMM URIs in order and marks the first as `not captured` using the archive index. It reads neither DIMM. Missing domain and chunk records appear alongside readable siblings.

Domain B reports `AllowsMirroring=true` and `AllowsSparing=true`. Its `high` chunk reports `IsMirrorEnabled=false`, omits `IsSpare`, and declares `MediaLocation="Remote"`. The `low` chunk reports `IsSpare=false`. Its media location stays `not reported` even though it lists DIMM references. The status lines also belong to individual resources. Domain B reports `Enabled` and `OK` with a `Warning` rollup, while `high` reports `Disabled` and `Critical`. Domain A explicitly reports `Status=null`, and `low` omits `Status`.

For an individual DIMM, `dimm.processor_uris()` returns its declared
`Links.Processors` in order and distinguishes omission, null and an empty array.
`dimm.processors(client)` reads those processors one hop. Inspect `items` for
readable processors and `failures` for individual URIs. A DIMM with no declared
targets produces no processor requests, even when its socket and the system's
processor collection are known. [DIMM relationship comparison](gofish/PUBLIC-EVIDENCE.md#processors-declared-by-a-dimm)

For a network adapter, call `adapter.processors(client)` to inventory the
offload processors in its top-level `Processors` collection. Readable members
keep collection order across pages. Check `failures` for any missing members.
An adapter that omits the link issues no processor requests, even when the
system lists CPUs or the adapter reports controllers.
[Adapter relationship comparison](gofish/PUBLIC-EVIDENCE.md#offload-processors-declared-by-a-network-adapter)

The [runnable example](../system_compute_example_wbtest.mbt) prints the model
and total cores of processors reporting `ProcessorType` as `CPU`, followed
by each DIMM's location and capacity in MiB. The processor collection also
returns other processor types. `TotalCores` includes disabled cores.
[DMTF ComputerSystem v1.27.0](https://redfish.dmtf.org/schemas/v1/ComputerSystem.v1_27_0.json) · [DMTF Processor v1.22.0](https://redfish.dmtf.org/schemas/v1/Processor.v1_22_0.json)

从仓库根目录运行下面的命令即可离线盘点合成系统。示例按声明顺序打印可读 CPU
的型号和核心数、DIMM 的位置和容量，并将失败成员的 URI 和状态码归入对应清单。

```sh
moon test --frozen --target native --deny-warn system_compute_example_wbtest.mbt
```

### Chassis environmental readings / 机箱环境读数

Fetch the service root and pass it to `client.list_chassis(root)`. Its `items`
contain the readable chassis in service order. Its `failures` map identifies
each unreadable member by URI. For strict discovery use `client.chassis()`.
[Offline multi-chassis comparison](gofish/PUBLIC-EVIDENCE.md#offline-multi-chassis-discovery)

On each readable chassis, inspect the reported health and health rollup, then
call `chassis.sensors(client)` to follow its advertised `Sensors` collection.
Each sensor supplies its own `ReadingType`, `Reading`, `ReadingUnits` and
`Status`. Read `items` for observations in service order and `failures` for
unreadable members keyed by URI. For a strict result, `client.sensors(resource)`
stops at the first failed member. Legacy `Thermal` and `Power` have separate
explicit readers. [DMTF Chassis v1.28.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_28_0.json)

For a single saved sensor, `reading_time()` returns the acquisition timestamp
with its original offset and fractional seconds. `reading_range_min()` and
`reading_range_max()` return the declared endpoints in the sensor's reading
units. `reading_accuracy()` gives the reported maximum absolute deviation in
those units. `precision()` gives the reported number of significant digits.
`reading_basis()` preserves the reported frame of reference as text. Each
accessor preserves omission and explicit null. The schema gives omitted
`ReadingBasis` an interpretation of `Zero`, while the archive shows it as `missing`.

The ambient sensor's `reading` is 23.5 Cel and already includes the device's
reported calibration offset of −0.75 Cel. `calibration_offset()` displays
that offset in the reading units. `calibration_time()` returns the original
last-calibrated timestamp, `2024-05-17T09:08:07.0040-03:30`. Each field
preserves its own missing or null state.

The ambient sensor archive reports these temperature pairs in `Cel`.
Each row comes from separate properties on the selected sensor.

| Reported quantity | Lower | Upper |
| --- | ---: | ---: |
| Equipment allowable operating values | −5.5 | 76.25 |
| Equipment allowable values adjusted for environmental conditions | −1.25 | 72.5 |
| Instrument reading range | −40.5 | 85.75 |
| Historical observations | 12 | 35 |
| Critical alarm thresholds | 5 | 70 |

Read the equipment limits with `min_allowable_operating_value()` and
`max_allowable_operating_value()`. Their `adjusted_` counterparts return
the equipment's reported adjustments. Each endpoint preserves zero, null
and omission independently.

Use `sensor.thresholds()` to read the saved threshold group. Each direction
has Caution, Critical and Fatal entries, plus independent CautionUser and
CriticalUser entries. A present entry exposes `reading` in the sensor's
reading units. For example, `upper_critical` reports 70 Cel in this archive
and `upper_critical_user` reports 68.5 Cel. The SDK keeps both values.

The same upper critical entry reports `activation = "Disabled"` alongside
the numeric reading of 70 Cel. Its `dwell_time` is the reported duration
beyond the threshold, and `hysteresis_duration` is the reported duration
back within it. The SDK preserves the original strings `PT1.250S` and
`PT2.500S`. The signed offset is `hysteresis_reading = -1.75` Cel,
read directly from the schema's `HysteresisReading` property. The example
prints the metadata beneath its own threshold when any of it is present.

A missing or null group remains distinguishable from an empty group. Inside
a group, a missing entry, a null entry, an entry without `Reading`, an
explicitly null `Reading`, and a numeric zero remain distinct.

The saved ambient sensor reports `2.5` through `sensing_frequency()`.
[Sensor v1.12.0](https://redfish.dmtf.org/schemas/v1/Sensor.v1_12_0.json)
defines this legacy number as an interval between readings, gives no unit
and marks it deprecated since v1.1.0. The sensor separately reports the
duration `PT0.750S` through `sensing_interval()` and the acquisition type
`PhysicalSensor` through `implementation()`. Each accessor reads its own
property and preserves omission or explicit null.

`average_reading()` returns the device-reported average in the same units as
`Reading`. `averaging_interval()` preserves the duration text, and
`averaging_interval_achieved()` reports whether the sensor collected enough
samples for that interval. A reported average can coexist with a `false` or
omitted completion flag.

`peak_reading()` and `lowest_reading()` give the extrema reported since the
last metrics reset, in the sensor's reading units. Their observation times
come from `peak_reading_time()` and `lowest_reading_time()`. Each accessor
preserves its own missing or null state, so a value without a timestamp
can still appear in the archive output.

`lowest_interval_reading()` and `peak_interval_reading()` read the extrema
reported over `AveragingInterval`, in the sensor's reading units.
`sensor_reset_time()` returns the recorded time of the last metrics reset
with its original offset and fractional seconds.

```sh
moon run examples/hardware --frozen --target native -- --sensor-reading-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack/Sensors/ambient-sample
```

For a metered energy sensor, `lifetime_reading()` gives the device-reported
lifetime accumulation. `lifetime_start_datetime()` preserves the timestamp
at which accumulation began. The archive reports a 12.5 kW.h reading since
the last metrics reset and 4832.75 kW.h over the sensor's lifetime.
For `ReadingType: EnergykWh`, `apparent_kvah()` and `reactive_kvarh()`
read the separately reported apparent and reactive energy. The same sample
reports 15.625 kVAh and −9.375 kVARh. Both fields retain their original
sign and distinguish zero, null and omission.

```sh
moon run examples/hardware --frozen --target native -- --sensor-reading-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack/Sensors/metered-energy
```

For a sensor with `ReadingType: Power`, the example shows the original
`Reading` in watts, `apparent_va()` in VA, `reactive_var()` in VAR and
`power_factor()` as a unitless fraction, and `phase_angle_degrees()` as the
reported signed angle between current and voltage. Each field preserves
zero, explicit null and omission independently.

The same 80.4 W sensor reports 32.5% power utilization through
`load_percent()` (deprecated in Sensor v1.1). Its `legacy_accuracy_percent()`
reads the estimated ± percent error from `Accuracy` (1.75%, deprecated in
v1.8). Its modern `reading_accuracy()` reports maximum absolute deviation in
reading units (0.4 W). The saved `RelatedItem` array contains one link while
`related_item_count()` returns the service's integer annotation of 3. Reading
the annotation leaves the linked resource untouched.

```sh
moon run examples/hardware --frozen --target native -- --sensor-reading-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack/Sensors/input-power
```

For a saved current or voltage sensor, the example displays `thd_percent()`
as total harmonic distortion in percent and `crest_factor()` as the reported
peak-to-RMS ratio. The synthetic current sensor reports 3.75% and 1.65.
Its `electrical_context()` identifies the conductors (`Line2ToNeutral`), and
`voltage_type()` identifies the monitored input (`AC`). Both read the selected
sensor's own fields and preserve unknown text, explicit null and omission.
The selected `Assignable current probe` reports `PowerSupply` in `physical_context()`
for the component being measured and `Input` in `physical_sub_context()` for its
use within that component. The caller reads its separately assigned `Feed B`
label with `user_label()`. Sensor v1.12.0 defines an empty string for an
unassigned label on a configurable sensor. The SDK also preserves omission
and explicit null when reading a saved record.

```sh
moon run examples/hardware --frozen --target native -- --sensor-reading-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack/Sensors/input-current
```

For the synthetic fan bank, the selected sensor reports an enabled reading of
37.5% and a separate speed of 1425.5 RPM. Its own health is OK. The
`sensor_group()` accessor returns a single `RedundantGroup` containing the
reported name, member links in archive order, and group status. The example
shows the number of declared inputs and their group's reported Warning health.
It reads only the fan bank record. `enabled()` and `speed_rpm()` preserve
reported false and zero, explicit null, and omission.

```sh
moon run examples/hardware --frozen --target native -- --sensor-reading-archive \
  tools/fixtures/power-cooling-locations.json /redfish/v1/Chassis/rack/Sensors/fan-bank
```

To view the synthetic current probe's asset identifiers, run the explicit demo
from the repository root or the root of the unpacked package:

```sh
moon run examples/hardware --frozen --target native -- --sensor-identity-demo
```

The demo reads the bundled `power-cooling-locations.json` fixture. The SDK's
`manufacturer()`, `model()`, `part_number()`, `spare_part_number()`, `sku()`
and `serial_number()` accessors return separate strings. An empty string,
an explicit null and an omitted field remain distinguishable. For example,
the synthetic probe reports `00042-P` for the installed part and `00042-S`
for the spare.

The [runnable example](../chassis_environment_example_wbtest.mbt) displays
inlet temperature in `Cel`, fan rotational frequency in `{rev}/min`, and
input power in `W`. It retains a reported zero, distinguishes omitted and
null readings, and prints the affected sensor URI on a 404. Each sensor's
health comes from its own status. [DMTF Sensor v1.12.0](https://redfish.dmtf.org/schemas/v1/Sensor.v1_12_0.json)

从服务根发现机箱后，示例分别显示机箱自身健康、汇总健康和各传感器的读数、单位、健康状态。
某个传感器不可读时仍可盘点其余成员。缺失或显式 null 的读数与实测零值分别显示。

```sh
moon test --frozen --target native --deny-warn chassis_environment_example_wbtest.mbt
```

### Environmental event history / 环境事件日志

Run the [offline SDK example](../examples/log_metadata/main.mbt) on the
[synthetic chassis archive](../tools/fixtures/power-cooling-locations.json) with this command.

```sh
moon run examples/log_metadata --frozen --target native -- \
  tools/fixtures/power-cooling-locations.json \
  /redfish/v1/Chassis/rack/LogServices/SEL
```

The example follows the selected log service’s `Entries` link inside the archive.
Each row keeps its own URI and displays both the record creation time and the
reported event time. Entries 17 and 3 each report sensor number 0. Entry 17
declares the outlet URI with generator `0X002a`. Entry 3 declares the inlet URI
with generator `0x00B4`. Entry 8 repeats the first generator, reports a null
sensor number and omits the event time and source link. Source URIs are displayed
as declarations and require no target reads.

From a discovered system or chassis, call `client.list_log_services(owner)`,
then `service.entries(client)` for each readable service. Both results expose
`items` in collection order and `failures` keyed by URI. A failed service
and a failed entry are reported in their respective collections. The strict
methods are `client.log_services(owner)` and `client.log_entries(service.resource)`.

The offline snapshot displays `Created` (when the record was created),
`Severity` and the synthetic `Message`. One page contains a temperature
warning and another contains a later record reporting a normal temperature.
[DMTF LogService](https://redfish.dmtf.org/schemas/v1/LogService.v1_9_0.json) · [DMTF LogEntry](https://redfish.dmtf.org/schemas/v1/LogEntry.v1_21_0.json) · [Offline comparison](gofish/PUBLIC-EVIDENCE.md#offline-environmental-event-history)

Use `entry.event_timestamp()` for the reported event time and `entry.created` for
the creation time of the log record. The former preserves the timestamp's offset
and fractional seconds. `entry.resolution()` returns the entry's advice as text,
including whitespace. Both accessors distinguish a missing field, JSON null and
an empty string. The existing `entry.resolved()` reads the separate boolean flag.
[Log entry comparison](gofish/PUBLIC-EVIDENCE.md#log-entry-event-time-and-resolution-text)

Read `entry.entry_code()` for the reported SEL code and `entry.event_type()`
for the legacy event classification. LogEntry v1.4.0 deprecated `EventType`;
older records can still report it. Both accessors return the original strings
and preserve missing and null independently of the record's `EntryType`.
[Log entry code and type comparison](gofish/PUBLIC-EVIDENCE.md#log-entry-code-and-event-type)

Use `entry.event_id()` for the service's event identifier and
`entry.event_group_id()` for its reported integer group, including zero.
Each returns a `Field` that preserves omission and JSON null. Retain the log
resource URI for each record, including when event IDs or group numbers repeat
across pages. Group numbers carry no chronological ordering.
[Event identifier comparison](gofish/PUBLIC-EVIDENCE.md#log-entry-event-identifiers)

For an IPMI System Event Log (`EntryType: SEL`) record, read the sensor number
and type directly from the entry. Each accessor preserves omission and JSON null.
Zero identifies sensor 0. The following snippet displays each field when the
entry supplies a value.

```moonbit
if entry.sensor_number() is Value(number) {
  println("Sensor number: " + number.to_string())
}
if entry.sensor_type() is Value(kind) {
  println("Sensor type: " + kind)
}
```

[SEL sensor field comparison](gofish/PUBLIC-EVIDENCE.md#sel-log-entry-sensor-fields)

Use `entry.generator_id()` for the SEL generator identifier. It preserves the
original hex prefix, leading zeros and letter case. Read a source URI separately
with `entry.origin_of_condition().uri`. Two records can report sensor number zero
and still have distinct generators and source URIs.
[SEL generator comparison](gofish/PUBLIC-EVIDENCE.md#sel-generator-identifiers)

`entry.origin_of_condition()` reads `Links.OriginOfCondition` and the
top-level `OriginOfConditionUnavailable` flag from the log entry already in
memory. Both fields distinguish omission, null and a reported value. The URI
uses the SDK's existing origin-relative Redfish path rules.

The example first indexes equipment reads and per-URI errors. For each log
entry it looks up the source URI in that snapshot. Each chassis match lists
the systems that explicitly declared that chassis in this inventory. HTTP 404
describes the inventory read. The entry's timestamp and severity describe the
historical record. An entry marked with `OriginOfConditionUnavailable: true`
retains its declaration and skips matching, even if the snapshot contains the
same URI.

日志所在机箱与来源机箱可以不同。来源 URI 匹配共享机箱的部件时，示例列出当前明确声明
该机箱的所有主机。来源缺失、未匹配、服务标记为不可用和盘点读取报错分别显示。
[历史日志来源的仓外对照](gofish/PUBLIC-EVIDENCE.md#historical-log-entry-origins)

For a historical alert and its follow-up, use
`entry.related_log_entry_links()` to read the URIs in `Links.RelatedLogEntries`.
The snapshot example indexes all readable entries by full URI before displaying
links, so a record can refer to another page or log service. A recorded member
failure keeps its URI and error. A link to an entry outside the snapshot stays
unmatched. Both operations use only the records already collected.

`entry.resolved()` preserves a reported boolean, omission and explicit null.
For a warning the example displays the service's value for that record. For
`Severity: OK` it ignores the flag as DMTF recommends. Equipment health comes
from the separate inventory read.

示例先索引各服务、各页中已读到的日志，再按声明顺序展示关联。条目的解决标记保留
true、false、未报告及 null；严重级别为 OK 时忽略该标记。关联条目时不会再次读取目标。
[Historical log relationships](gofish/PUBLIC-EVIDENCE.md#historical-log-relationships)

## Reading a local inventory archive

Run the inventory example with the one file you want to inspect:

```sh
moon run examples/inventory_snapshot --frozen --target native -- --archive snapshot.json
```

Use the [same UTF-8 archive format and file limits](#comparing-drive-snapshots)
as the drive comparison. Include the saved `/redfish/v1/` response and the exact
request URI for each captured response, including its query when there was one.
The service label is required by the format but is neither verified nor printed.

This command opens only the selected local file. It follows declarations
reachable from the saved root and prints only CPU core counts and DIMM capacity,
root or system storage with RAID volume/member/spare capacity and drive block
size, and chassis health, rollup and temperature. It does not print raw bodies,
invent missing links, or visit logs or configuration. Paths in the report omit
queries. Unrecognized health/RAID strings and nonstandard temperature units are
labeled `unrecognized`, not copied into the summary.

For a chassis with no modern `Sensors` link (missing or null), the example can
read a declared, saved `Chassis.Thermal` resource. It reports embedded
`Temperatures` as `legacy_temperature` records with Celsius measurements,
the source Thermal path and the zero-based array position. It does not follow
fragments or use legacy values to replace missing modern sensors or pages.
[DMTF Chassis v1.24.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_24_0.json) ·
[DMTF Thermal v1.7.3](https://redfish.dmtf.org/schemas/v1/Thermal.v1_7_3.json) ·
[GoFish v0.27.0 Chassis.Thermal](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/chassis.go#L1061-L1065)

A declared resource or continuation without a saved body is an incomplete
capture, not a response from a BMC. A saved standard Redfish error object is
instead unreadable, not an empty collection or a missing capture. The offline
report never infers an HTTP status or prints error codes or messages.
An incomplete collection page is identified by its page number and path
without a query, distinct from missing members.
[DMTF Redfish error response format](https://redfish.dmtf.org/schemas/DSP0266_1.20.1.html#error-responses)
Earlier readable members still appear. In a saved expanded collection, an
unreadable inventory field in one parsed member does not hide its readable
peers on the same page. The archive view requires an explicit `Members` array
on each attempted collection page. An empty array is a valid capture; an
absent/null array or a link-only object is unreadable and remains a page
failure. The report does not validate unrelated metadata.
[DMTF ComputerSystemCollection](https://redfish.dmtf.org/schemas/v1/ComputerSystemCollection.json) ·
[DMTF SensorCollection](https://redfish.dmtf.org/schemas/v1/SensorCollection.json)
Undeclared links are shown separately
from empty collections. The archive report uses the exact volume and drive
capacity readers, not the legacy Double inventory fields. Valid nonnegative
integer tokens through signed 64-bit range are preserved. An unreadable
capacity does not hide the drive URI, readable block size, or another drive
role. No rows for a group does not establish that the hardware has none.
Running without arguments still shows the full built-in synthetic example.

To include the drives of a standalone shelf even if it has no volumes, append
`--include-direct-drives`. It reads the saved `Storage.Drives` links on each
reported root or system Storage resource. These rows are `storage_drive`
records with their Storage owner, not RAID members or dedicated spares. The flag
does not infer allocation or fill in unknown volume role declarations. Without
the flag, this archive command does not follow these direct drive links.
[DMTF Storage v1.21.0](https://redfish.dmtf.org/schemas/v1/Storage.v1_21_0.json)

To inspect storage hosts declared in a separate root catalog, append
`--include-storage-hosts`. It follows only `ServiceRoot.StorageSystems` and
each captured host's own `Storage` link, then uses the same volume and drive role
readers. The JSON identifies the host and the storage context separately from
root Storage and ordinary Systems storage. No volume role is inferred, and the
flag does not read the host's CPU, memory or a sibling StorageServices catalog.
The direct drive flag can be used at the same time for those declared subsystems.
[DMTF ServiceRoot v1.20.0](https://redfish.dmtf.org/schemas/v1/ServiceRoot.v1_20_0.json) ·
[GoFish v0.27.0 Service.StorageSystems](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/serviceroot.go#L531-L537)

Use `--include-storage-services` to report volumes declared directly by a
captured Swordfish storage service. This follows `ServiceRoot.StorageServices`
then each service's `Volumes` link, and does not follow `StorageSubsystems`,
service drives, pool, policy or share links. The usual exact capacity and
volume drive roles are shown; JSON associates a volume through
`storage_service_uri`, not `storage_uri`. It does not replace any other
storage inventory path.
[Swordfish StorageService v1.7.0](https://redfish.dmtf.org/schemas/swordfish/v1/StorageService.v1_7_0.json) ·
[GoFish v0.27.0 StorageService.Volumes](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storageservice.go#L440-L449)

For automation, append `--json` after the archive path. Stdout is one JSON
object with `schema_version: 1`, `scope: "declared_archived_inventory"`,
`incomplete`, `truncated` and ordered `records`. The text and JSON modes
use the same traversal and report fields. A reported value has
`{"state":"value","value":...}`; missing and explicitly null fields have
`{"state":"missing"}` and `{"state":"null"}`. Unrecognized enums and
unreadable fields have their own states. Byte counts are decimal strings to
preserve integer precision. Member and dedicated spare records carry distinct
`role` values. Diagnostics distinguish `location: "page"` with a one-based
`page_number` from `location: "member"`; URLs are not returned with queries.

`incomplete` indicates failed reads, unreadable reported fields, or output
truncation among the declared paths this mode inspects. It does not certify
the rest of the service or treat undeclared links as an empty inventory.
At most 10,000 records are emitted. If the limit is exceeded,
`truncated` and `incomplete` are both true. A successfully inspected partial
archive still exits successfully by default, as in text mode; an invalid input
does not produce a report.

For a script that requires the attempted reads, add `--require-captured`. The
same text or JSON report is still written to stdout. The command exits with
status 2 if that report is incomplete, including if the JSON output was
truncated; it exits 0 if no attempted read was incomplete. An undeclared
optional link does not trigger status 2, and success does not certify the
whole service. Invalid input remains a separate error without a report.

## Saved storage health

Read one storage service and select one of its storage groups by URI in the
bundled [synthetic archive](../tools/fixtures/storage-group-mappings.json).

```sh
moon run examples/storage_health --frozen --target native -- \
  tools/fixtures/storage-group-mappings.json \
  /redfish/v1/StorageServices/site \
  /redfish/v1/Storage/array/AccessSets/B
```

The [example](../examples/storage_health/main.mbt) replays the service’s
storage groups, consistency groups, connection records and endpoints in memory.
Each row uses that resource’s own `Status`. Connections and endpoints are
listed at service scope. Only the selected storage group’s explicit `Volumes`
entries are expanded. Parent groups, LUN mappings and endpoint links are
left unexplored.

For the three volume references in group B the example prints:

```text
Volume /redfish/v1/Storage/array/Disks/09 | status=not reported
Volume /redfish/v1/Storage/array/Disks/73 | state="StandbyOffline" health="Warning" rollup=not reported
Volume /redfish/v1/Storage/array/Disks/unavailable | not captured
```

Volume 09 was captured without a `Status` property. Volume 73 reports its
state and health and omits `HealthRollup`. The last URI has no entry in the
archive. Explicit JSON `null` prints as `null`. Successfully read members keep
their declared order, followed by read failures sorted by URI.

把最后一个参数改为 `/redfish/v1/Storage/array/AccessSets/A` 可看到
`Volumes | not reported`。该组有 LUN 映射，但没有声明 `Volumes`。端点和连接
行均来自服务自己的清单。每行单独显示该资源报告的状态，未采集的资源保留 URI。

## Comparing drive snapshots

Run `python3 tools/test_packaged_inventory.py --drive-diff` to execute the
packaged example from an independent module, or run
`moon run examples/drive_snapshot_diff --frozen --target native` from this checkout.

The no-argument command uses its built-in synthetic example. To compare
two local captures, supply two nonempty regular JSON files (up to 16 MiB
each) and the same known `Storage` URI explicitly:

```sh
moon run examples/drive_snapshot_diff --frozen --target native -- --archives earlier.json later.json /redfish/v1/Storage/catalog/B
```

Each file is UTF-8 JSON with unique keys, an identical caller-supplied
`service` label for the same service, and a `resources` object keyed by
full origin-relative Redfish request URI. Its values are the already
saved resource bodies, not alternate network destinations. For example:

```json
{
  "service": "example-shelf",
  "resources": {
    "/redfish/v1/Storage/catalog/B": {
      "Drives": [{"@odata.id": "/redfish/v1/Chassis/A/Drives/1"}]
    },
    "/redfish/v1/Chassis/A/Drives/1": {"Id": "1", "Name": "Data disk"}
  }
}
```

The label is not authenticated. Use captures from the same real service
and supply a consistent label yourself. The command reads those two
files only, does not capture anything or contact a device, and never
prints raw archive bodies. It rejects malformed archives, differing
labels, or a missing selected storage resource. A declared drive with
no saved body is `not captured in this snapshot`, not a confirmed HTTP
404; an unparseable captured drive body or a saved standard error response
is `unreadable`. The archive recognizes the envelope only if the sole
top-level property is `error` with string `code` and `message` fields inside.
Keep local
files and output private if they include real asset metadata.

Compare the same service and storage subsystem URI in both snapshots.
`Storage.Drives` declares membership. `storage.drives(client)` supplies the
observed drive resources and read failures keyed by URI. The example checks for
an explicit array in each owner, matches full origin-relative URIs, then displays
the read result next to each membership change. A new name or a different list
position does not change the URI match.
[DMTF Storage v1.21.0](https://redfish.dmtf.org/schemas/v1/Storage.v1_21_0.json) ·
[GoFish v0.27.0 Storage.Drives](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/storage.go#L741-L744) ·
[GoFish per-URI results](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/entity.go#L573-L612)

To compare the role declarations for one volume, use the same two archives
and select the already known Volume URI rather than a Storage subsystem:

```sh
moon run examples/drive_snapshot_diff --frozen --target native -- --archives earlier.json later.json --volume /redfish/v1/Storage/catalog/B/Luns/primary
```

Only `Volume.Links.Drives` and `Volume.Links.DedicatedSpareDrives` declare
the two roles here. An explicit array in both captures is needed to show a
change in that role. A missing, null or unreadable declaration suppresses
changes for only that role. Neither another role nor `Drive.HotspareType` is a
fallback. A URI can leave one role and enter the other in the report, but that
only describes the two saved declarations, not a physical change or its cause.
The volume and member identities are bounded query-free Redfish paths; names,
serials and service labels are not printed in this mode. The volume needs a
captured resource in both files, but unrelated geometry such as a capacity
outside the legacy Double range does not block its role comparison. Drive read
status still reflects the typed drive observation.
[GoFish v0.27.0 volume drive roles](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/volume.go#L1018-L1026)

Append `--json` to either archive comparison for one stdout JSON object with
`schema_version: 1` and scope `archived_drive_declarations`. It identifies the
selected `target_kind` and `target_uri` and returns `roles`: `storage_drive`, or
`member` and `dedicated_spare`. Each role gives its earlier/later declaration
state (`array`, `missing`, `null`, or `unreadable`). Drive rows are produced only
if both declarations are arrays: `membership` is independent of each side's
`declared` flag and `capture` state (`read`, `not_captured`, `unreadable`,
`read_not_observed`, or `not_applicable`). An explicit empty array can support a
membership change; an unreported declaration cannot.

The JSON excludes names, serials, labels, original response bodies, and URI
queries. Comparison still uses the full declared URIs internally. If different
links would appear identical after dropping their queries, their displayed
URIs are null and the role is incomplete. The per-role output limit is 10,000
rows; `incomplete` marks unknown declarations, incomplete captures or
unrepresentable identities, and `truncated` marks that output limit. This
reports changes in saved declarations, not physical actions. The existing
text and JSON modes still exit successfully for a partial report by default.

For automation, append `--require-captured` to either archive comparison.
The text or JSON report is unchanged. Status 2 means that a selected role
cannot be compared or a declared drive read is incomplete; in JSON mode it
also covers records made unavailable by URI redaction or output truncation.
Status 0 means no such problem was observed, not that either full service
was captured. An invalid input still fails separately without a report.

In the example the old drive remains readable at its URI in the later fixture
after the shelf drops its link. A different, still-declared URI returns 404.
A drive on a second chassis has the same name and local Id as the first.
An explicit empty array reports zero members. Omission or null leaves membership
unknown. The comparison describes the shelf's declarations at the two observation
times. Physical removal or replacement at a reused URI requires separate evidence.

The pinned GoFish comparison checks the two declaration lists, names, local IDs,
404 attribution and requested URIs with an in-memory client. Reproduce it with
`(cd tools/gofish && GOPROXY=off GOSUMDB=off go test -mod=readonly -count=1 -run '^TestDriveSnapshotMembership$' .)`.

## Verification boundary / 验证边界

Native tests cover three-state values, unknown enums, units and malformed fields.
The existing local HTTP/HTTPS suite checks linked pagination, deduplication, shared
budgets, absent/null/empty, 403/404, unsafe links and no partial results. The GoFish
comparison adds 18 unchanged hash-pinned DMTF files and a separate 13-route synthetic
modern graph. Both implementations are checked against independently extracted defined
fields. GoFish's zero defaults do not establish missing/null equivalence.

单测覆盖三态值、未知枚举、单位和畸形字段；本机 HTTP/HTTPS 测试覆盖新链接的分页、去重、
共享预算、缺失/null/空集合、错误与不返回部分结果。GoFish 对照使用 18 个固定哈希的
未修改 DMTF 文件，以及独立的 13 路由现代资源合成图；两端各自对照从原输入提取的有值字段。
GoFish 零值默认行为不用于证明缺失/null 语义相同。

See [REFERENCE.md](REFERENCE.md), [COMPARISON.md](COMPARISON.md) and
[ACCEPTANCE.md](ACCEPTANCE.md). This is selected interoperability evidence, not physical
BMC, vendor, complete Redfish/Swordfish or firmware compatibility certification.

来源、对照和验收边界见以上文档。这是选定子集互通证据，不是真实 BMC、厂商、完整
Redfish/Swordfish 或固件兼容性认证。

<a id="extended-read-only-inventory-unreleased--扩展只读清单未发布"></a>

## Extended read-only inventory / 扩展只读清单

The second increment adds selected views, not a full schema graph:
第二批增加以下选定视图，不引入完整 schema 图或自动递归扫描：

| View / 视图 | Selected data / 选定字段 |
| --- | --- |
| `Storage`, `Drive`, `Volume` | Storage status; drive identity, protocol, bus speeds, media, capacity, block size, predicted failure and remaining media life; volume capacity, optimum I/O size, VolumeType and RAIDType / 存储状态；磁盘资产、协议、总线速率、介质、容量、块大小、故障预测和介质剩余寿命；卷容量、最佳 I/O 大小及两个独立类型字段 |
| `EthernetInterface` | MAC addresses, hostname/FQDN, enabled, MTU bytes, speed Mbps, duplex and link state / MAC、主机名、启用状态、MTU 字节数、Mbps 速率、双工和链路状态 |
| `NetworkAdapter` | Physical adapter manufacturer, model, serial/part and status / 物理适配器厂商、型号、序列号/部件号及状态 |
| `Port` | Reported link status, current speed in Gbps and Ethernet interface links / 端口报告的链路状态、当前速率（Gbps）和以太网接口链接 |
| `LogService`, `LogEntry` | Service status/capacity/overwrite metadata; entry type, severity, timestamp, message ID/text/arguments / 日志服务状态、容量及覆盖策略；条目类型、等级、时间、消息标识/正文/参数 |
| `SoftwareInventory` | Firmware or software version, software ID, manufacturer, minimum version, Updateable and status / 固件或软件版本、软件标识、厂商、最低版本、可更新标记及状态 |
| `Bios` | AttributeRegistry string and current Attributes object / 属性注册表标识及当前属性对象 |

All views retain `resource` and raw JSON. `Field` preserves false, zero, empty arrays
and empty BIOS objects. Unknown enum strings remain unchanged. Boolean fields must
be JSON booleans, BIOS Attributes must be an object, and MessageArgs must be an array
of strings. BIOS attributes are not coerced to strings or classified as writable.
Capacities, speeds in Mbps and log record counts use nonnegative integral
`Double` values capped at 9,007,199,254,740,991 (2^53−1). Larger values fail to
preserve integer precision. This is a deliberately bounded selected-field decoder, not
full Redfish numeric/schema validation. Original parsed JSON is available for wider
application-specific handling. HTTP decoding preserves number spellings and checks exact
integrality before Double rounding; `1.0000000000000001` and `1e-9999` are rejected.
Mathematically integral `1.0` and `1e3` remain accepted. Caller-created Json that has already
lost its number spelling cannot recover discarded precision; parse external JSON with
`preserve_number_repr=true`. Raw JSON reserialization retains the preserved spelling.
Capacity is reported in bytes and Ethernet interface speed in Mbps.

所有视图保留原资源及 JSON；false、零、空数组和空属性对象均是有效值。未知枚举原样保留。
布尔字段须为 JSON 布尔值，BIOS Attributes 须为对象，MessageArgs 须为字符串数组；
不把 BIOS 属性强制转换为字符串，也不推断写权限。容量、Mbps 速率和日志记录计数使用非负整数 Double，
上限为 2^53−1；超过范围报错，不作为已四舍五入的类型化整数返回。这是有界字段解码，
不是完整数值或 schema 验证。HTTP 解码保留数字原文，在浮点舍入前校验整数性，拒绝
`1.0000000000000001`、`1e-9999`，继续接受数学上为整数的 `1.0`、`1e3`。
调用者的 Json 若已丢失原文则无法恢复精度；自行解析外部 JSON 时应启用
`preserve_number_repr=true`。raw JSON 再序列化保留数字拼写。容量单位为字节，以太网接口速率单位为 Mbps。

On a saved drive, `asset_tag()`, `sku()`, and `spare_part_number()` read the
three reported inventory strings. The installed part and serial numbers remain
available in `part_number` and `serial_number`. Use `firmware_version()` and
`hardware_version()` for the explicit version strings. The separate `revision`
field retains the manufacturer's revision. Each accessor preserves whitespace,
leading zeros, an empty string, a JSON null, and omission.

The following example prints identifiers from a built-in synthetic drive:

```sh
moon run examples/hardware --frozen --target native -- --drive-identity-demo
```

Use `drive.drive_form_factor()` for the installed drive, `drive.slot_form_factor()`
for its slot, and `drive.rotation_speed_rpm()` for the reported revolutions per
minute. Each accessor reads only its own saved property. The two form factors
retain unknown strings. The speed retains fractions and zero; an omitted or
null speed stays distinct even when the media type is known.

The same example shows `drive.protocol` for the current controller protocol,
`drive.slot_capable_protocols()` for the ordered protocols the slot can support,
and `drive.multipath()` for the drive's reported multipath capability. The
protocol list preserves repeated entries, unknown text and null positions.
An explicit false, null and omission remain distinct. The saved record provides
no count or status of active paths through these fields.

The demo also displays `drive.location_indicator_active()`, the legacy
`drive.indicator_led()` text, and `drive.ready_to_remove()` from the same
record. Readiness describes what the system reported at capture time. Each
reader preserves its own missing or null value independently of the other two
and of the separate `StatusIndicator`.

Use `drive.write_cache_enabled()` for the saved cache flag and
`drive.hot_spare_replacement_mode()` for the replacement policy reported on
that drive. The demo prints the two values independently. The current spare
type, when reported, remains available through `drive.hot_spare_type()`.

```sh
moon run examples/hardware --frozen --target native -- --drive-physical-demo
```

`drive.capable_speed_gbps()` reads the drive's maximum supported bus speed.
`drive.negotiated_speed_gbps()` reads its current speed on the link to the
storage controller. Both return `Field[Double]` in Gbit/s and preserve zero,
fractions, omission and explicit null. Each accessor decodes only its own field.
[DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)

两个方法分别读取磁盘报告的最高总线速率和当前协商速率，单位均为 Gbit/s。
零、小数、缺失和显式 null 各自保留。某个速率类型有误时，仍可读取另一速率和既有磁盘清单。

`drive.block_size_bytes()` returns the drive's smallest addressable unit in bytes
as `Field[Int64]`. Omission, explicit null and zero give `Missing`, `Null` and
`Value(0)`. The decoder accepts signed 64-bit integer tokens. For caller-parsed
JSON, use `preserve_number_repr=true` to retain the original digits. If only a
`Double` is available, magnitudes of 2^53 or greater raise `InvalidResponse`.

For a single drive payload with a malformed measurement, use
`let readings = resource.drive_measurements()`. Its `capacity_bytes()`,
`block_size_bytes()`, `capable_speed_gbps()` and `negotiated_speed_gbps()`
validate each measurement on demand. The strict `resource.drive()` still
validates capacity when constructing the inventory view.

`drive.block_size_bytes()` 返回磁盘最小可寻址块的字节数，区分缺失、null 和零。
需要同时盘点容量、块大小及两种速率时，可从同一资源调用 `resource.drive_measurements()`，
再分别读取四项。如果某项类型不对，其余三项仍可读取。自行解析 JSON 时可用
`preserve_number_repr=true` 保留大整数原文；仅剩浮点值且绝对值达到 2^53 时会报错。

For exact raw capacity bytes from an already-fetched drive resource, use
`resource.drive_measurements().capacity_bytes_exact()`. It keeps missing,
null and zero separate and accepts nonnegative signed-64-bit JSON integer
tokens, including values above the legacy `Double` limit. Use
`preserve_number_repr=true` when parsing a saved JSON response yourself.
Rounded numbers at or above 2^53 cannot be recovered and are rejected.
The accessor does not fetch resources or change the strict `resource.drive()`
or `Drive.capacity_bytes` contracts. It does not convert decimal or exponent
tokens to integers.

已取得磁盘原始资源时，可用 `resource.drive_measurements().capacity_bytes_exact()`
精确读取非负 Int64 字节数，区分缺失、null 和零。自行解析保存的响应时保留数字原文；
达到 2^53 且原文已丢失时拒绝读取。原有 `resource.drive()` 和 Double 容量不变，
新接口不把小数或指数写法转换成整数。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#offline-exact-drive-capacity)

`Drive.predicted_media_life_left_percent` exposes the device's reported
`PredictedMediaLifeLeftPercent` as a finite `Double` in percent. An omitted or
null field yields `Null`. Zero and fractional values are retained, and
`resource.json` preserves whether the property was present.

`Drive.predicted_media_life_left_percent` 以有限 `Double` 读取磁盘报告的介质剩余寿命
百分比。缺失或显式 null 返回 `Null`，保留零和小数。原字段是否存在可从 `resource.json` 查询。

`Volume.optimum_io_size_bytes` reads the reported `OptimumIOSizeBytes` as an
exact signed 64-bit byte count. A missing or null field yields `Null`. Zero is
retained, and decimal tokens, strings and values outside the range are rejected.

`Volume.optimum_io_size_bytes` 读取设备报告的最佳 I/O 字节数，保留精确的有符号 64 位整数。
缺失或显式 null 返回 `Null`，保留零，拒绝小数写法、字符串和越界值。

`EthernetInterface.mtu_size_bytes` reads the reported `MTUSize` as a signed
64-bit integer in bytes. The field retains `Missing`, `Null` and explicit zero.
Decimal tokens and values outside the signed 64-bit range are rejected.

`EthernetInterface.mtu_size_bytes` 以有符号 64 位整数读取报告的 MTU 字节数。
保留 `Missing`、`Null` 和显式的零，拒绝小数写法和越界值。

Use `resource.port().link_status` on an already loaded Redfish `Port` resource.
The field retains `Missing`, `Null` and each reported string, including `LinkDown`
and `NoLink`.

已读取的 Redfish `Port` 资源可用 `resource.port().link_status` 取得链路状态字段。
它保留 `Missing`、`Null` 以及设备报告的字符串，包括 `LinkDown` 和 `NoLink`。

`Port.current_speed_gbps` reads `CurrentSpeedGbps` in gigabits per second as
`Field[Double]`. It preserves fractional values, zero, `Missing` and `Null`.
`EthernetInterface.speed_mbps` uses megabits per second.

`Port.current_speed_gbps` 以 `Field[Double]` 读取 `CurrentSpeedGbps`，单位为 Gbps。
保留小数、零、`Missing` 和 `Null`。`EthernetInterface.speed_mbps` 的单位为 Mbps。

Port v1.7.0 introduced `Links.EthernetInterfaces` for the direct Ethernet
interface associations advertised by this physical port.
[DMTF Port v1.7.0 schema](https://redfish.dmtf.org/schemas/v1/Port.v1_7_0.json)

DMTF 从 Port v1.7.0 引入 `Links.EthernetInterfaces`。该数组只列出此物理端口声明的直接关联。
[DMTF Port v1.7.0 schema](https://redfish.dmtf.org/schemas/v1/Port.v1_7_0.json)

`port.ethernet_interface_links()` returns the `@odata.id` URIs in
`Links.EthernetInterfaces` in the order advertised by the loaded port. It
validates each URI with the standard Redfish path check and preserves
`Missing`, `Null` and an explicit empty array. `Missing` leaves the port's
associations unknown. Ethernet interfaces may still appear in the system or
manager's own interface collection. Pass the advertised URIs to
`client.get_objects(uris, Resource::ethernet_interface)` to read them.
A 404 for an advertised URI is recorded by URI in `TypedCollection.failures`.
Successful reads remain in `TypedCollection.items`.
The array contains direct resource links and needs no collection pagination.

`port.ethernet_interface_links()` 按已读取端口公布的顺序返回
`Links.EthernetInterfaces` 中的 `@odata.id` URI。它使用现有 Redfish 路径校验，
保留 `Missing`、`Null` 和显式空数组。`Missing` 表示该端口的关联未报告，系统或管理器
的独立接口清单仍可能包含网卡。通过 `client.get_objects(uris, Resource::ethernet_interface)`
可逐项读取已声明的 URI。某个已声明 URI 返回 404 时，`TypedCollection.failures` 按 URI
记录失败，成功资源仍保留在 `TypedCollection.items`。直接资源链接无需集合分页。

For each readable interface, `ipv4_addresses()` and `ipv6_addresses()` read the
reported current address lists independently. Each entry exposes `address` and
`address_origin`. The SDK preserves the reported order and distinguishes missing,
null and empty lists. An empty list reports zero current addresses for that family.
The offline hardware example reads both lists inside the `get_objects` decoder so
an interface read or decode error stays with its URI and the port that declared it.
Run `moon run examples/hardware --frozen --target native` to see the synthetic inventory.

对每个可读接口分别调用 `ipv4_addresses()` 和 `ipv6_addresses()`，按报告顺序取得当前
地址及其来源。缺失、null 和空列表可区分，空列表表示该地址族当前没有地址。硬件示例在
`get_objects` 的解码函数内读取两个列表，在所属端口下报告失败的接口 URI，并保留其余接口。

In an environment with test loopback, run
`python3 -B tools/test_port_ethernet_links.py`. The fixture advertises two
interfaces in reverse order and inserts a 404 between them in the partial
case. The comparison checks the returned order and the failed URI with the
cached GoFish v0.27.0 reference. Use `--moonbit-only` when the reference is
unavailable or `--build-only` to compile without a listener.

在支持测试回环的环境运行 `python3 -B tools/test_port_ethernet_links.py`。
夹具逆序声明两张网卡，并在部分失败用例中将一个 404 链接放在中间。对照检查返回顺序
与失败 URI，使用本地缓存的 GoFish v0.27.0。缺少参考时可加 `--moonbit-only`，
只编译可加 `--build-only`。

`adapter.identifiers()` returns the adapter's own `DurableName` and `DurableNameFormat` pairs in declaration order, including duplicates. Each pair belongs to its reporting adapter URI. Controller identifiers and port IDs stay on their respective records. An omitted array, explicit null and an empty array remain distinguishable.
[Saved network adapter comparison](gofish/PUBLIC-EVIDENCE.md#reported-network-adapter-identifiers)

For a `NetworkAdapter` returned by `client.network_adapters(chassis)`, call
`adapter.ports(client)` to read its advertised `Ports` collection. An absent
or null link returns `Null` items without a request. A present link must have
a valid `@odata.id`. The reader follows collection pages, uses inline ports
directly and fetches linked members. Successful ports stay in service order.
Inspect `failures` for member URIs or, if a page failed, the initial collection
URI. For older inventories, call `adapter.network_ports(client)` to read the separate `NetworkPorts` collection. Its `NetworkPort` records expose `PhysicalPortNumber` as text, `LinkStatus`, and `CurrentLinkSpeedMbps` as an integer. Call either reader explicitly. Each keeps readable members in order and identifies individual failed URIs.

Use `NetworkPort::supported_link_capabilities()` for each legacy port's technology and integer `CapableLinkSpeedMbps` list. On a modern port, `Port::link_configuration()` exposes each row's technology and fractional `CapableLinkSpeedGbps` list. These saved lists retain row order, units, empty arrays and missing fields. Read `current_link_speed_mbps` or `current_speed_gbps` on the same member for the reported current value.

### Running the network reports from a local ZIP

With the native toolchain and `moonbitlang/async` 0.22.1 prepared in the 0.2.0 checkout, `moon package --frozen` writes `_build/publish/pangbit-moonredfish-0.2.0.zip`. Extract it into an empty directory. The ZIP includes both network reports and their synthetic MoonRedfish fixtures. DMTF defines the resource fields used by the [Port](https://redfish.dmtf.org/schemas/v1/Port.v1_15_0.json) and [NetworkDeviceFunction](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunction.v1_11_1.json) examples.

The ZIP leaves dependencies out, and `--frozen` skips dependency installation. From the freshly unpacked root, set `PREPARED_CHECKOUT` to the absolute path of the prepared source checkout and copy its pinned dependency once. Then run either README command from this unpacked root.

在新解包的根目录，将 `PREPARED_CHECKOUT` 设为已有依赖的源码目录绝对路径，执行下列命令复用固定版本的依赖，再从此处运行 README 的两条报告命令。

```sh
: "${PREPARED_CHECKOUT:?Set this to the prepared MoonRedfish checkout}"
dep="$PREPARED_CHECKOUT/.mooncakes/moonbitlang/async"
grep -Fxq 'version = "0.22.1"' "$dep/moon.mod" &&
  test ! -e .mooncakes/moonbitlang/async &&
  mkdir -p .mooncakes/moonbitlang &&
  cp -R "$dep" .mooncakes/moonbitlang/async
```

### Saved port capabilities as JSON

```sh
moon run examples/port_speeds --frozen --target native -- --port-capabilities-json \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1
```

The command selects one saved modern Port by its exact archive key and writes a single object to stdout. `schema_version` is `1`. The `port` object contains only the reported `Width`, `CurrentSpeedGbps`, `LinkStatus` and `LinkConfiguration`. An absent property is omitted. Explicit `null`, empty arrays, false and zero retain their JSON representations. A missing record, a saved error response or an explicitly different resource type makes the command fail.

In the sample, `port.Width` is 8 and `port.CurrentSpeedGbps` is 25. `port.LinkConfiguration[0]` reports Ethernet with autonegotiation disabled and a first allowed pair of 2.5 Gbit/s per lane at width 4. Row 1 is null. Row 2 also reports Ethernet, with autonegotiation enabled and an empty pair list. Use the array position when processing repeated technologies. An integer-aware JSON reader preserves full-width counts.

### Reading individual saved port fields

Use `Port::auto_speed_negotiation()` to read whether each saved
`LinkConfiguration` row reports speed autonegotiation capability and whether
it reports autonegotiation enabled. The array retains the same row positions
as `link_configuration()`, including null rows and repeated technologies.
In the sample, Ethernet appears at indices 0 and 2 with different settings.
[DMTF Port v1.15.0](https://redfish.dmtf.org/schemas/v1/Port.v1_15_0.json)

```sh
moon run examples/port_speeds --frozen --target native -- --port-auto-speed-negotiation \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1
```

`Port::width()` reads the selected port's own physical transport link count (lanes or PHYs).
The sample reports eight physical links, a configured width of four in its first pair,
and a current speed of 25 Gbit/s. The active lane count is unspecified.
[DMTF Port v1.15.0](https://redfish.dmtf.org/schemas/v1/Port.v1_15_0.json)

```sh
moon run examples/port_speeds --frozen --target native -- --port-width \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1
```

For the speed and width pairs allowed for autonegotiation, read
`Port::configured_network_links()`. The outer index matches
`link_configuration()` and `auto_speed_negotiation()`; each inner index
identifies one pair in that row. Speed is Gbit/s **per lane**, including
protocol overhead. The width is reported separately. An explicitly empty
pair list allows any otherwise available pair for that row. An omitted
list leaves the restrictions unreported. [DMTF Port v1.15.0](https://redfish.dmtf.org/schemas/v1/Port.v1_15_0.json)

```sh
moon run examples/port_speeds --frozen --target native -- --port-configured-links \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1
```

On a modern port, `link_state()` gives the desired administrative link state, `link_status` gives the observed link report and `link_network_technology()` reads the current technology from that port. `status()` reads its own `State`, `Health` and `HealthRollup`. An omitted field appears as `not reported`, explicit null as `null`, and reported strings are quoted in the operational output. The `peer` adapter in the same archive demonstrates an unrecognized link report and an omitted current technology.
[Saved state comparison](gofish/PUBLIC-EVIDENCE.md#modern-port-operational-state)

The example prints the member URI and resource `Id` alongside the hardware-defined `port_id()`. `port_medium()` reads the physical medium and `port_protocol()` the reported wire protocol. The `peer` member has resource `Id` `P2`, physical `PortId` `0007`, a null medium and protocol `FutureFabric`. [Port identity comparison](gofish/PUBLIC-EVIDENCE.md#modern-port-identity-medium-and-protocol)

On both `NetworkPort` and `Port`, `max_frame_size_bytes()` reads the reported frame limit and `signal_detected()` reads the port’s signal report. The saved legacy P9 reports a 9216-byte maximum and a detected signal while its link is down. For the interface MTU, read `EthernetInterface.mtu_size_bytes` on the interface itself. [Frame and signal comparison](gofish/PUBLIC-EVIDENCE.md#port-frame-size-and-signal-detection)

For a legacy `NetworkPort`, `active_link_technology()` reads the configured technology. `flow_control_configuration()` reads the local IEEE 802.3x setting and `flow_control_status()` reads the Ethernet behavior negotiated with the partner. Legacy P1 reports `TX_RX` locally and `RX` as the negotiated result. [Legacy flow control comparison](gofish/PUBLIC-EVIDENCE.md#legacy-port-link-technology-and-flow-control)

Use `Port::fibre_channel_connection_type()` to read the selected port's
`FibreChannel.PortConnectionType` text verbatim. The sample reports
`NotConnected` for this property, `LinkUp` for `LinkStatus`, and `FC` for
`PortProtocol`. Each comes from its own field in the archive.
[DMTF Port v1.15.0](https://redfish.dmtf.org/schemas/v1/Port.v1_15_0.json)

```sh
moon run examples/port_speeds --frozen --target native -- --port-fc-connection-type \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/3
```

On a modern `Port`, `flow_control_configuration()` reads the local IEEE 802.3x
setting at `Ethernet.FlowControlConfiguration`. `flow_control_status()` reads
the separately reported result negotiated with the link partner at
`Ethernet.FlowControlStatus`. In the sample below the nested fields report
`TX_RX` and `RX`; deliberately conflicting top-level fields belong to the
legacy layout. [DMTF Port v1.15.0](https://redfish.dmtf.org/schemas/v1/Port.v1_15_0.json)

```sh
moon run examples/port_speeds --frozen --target native -- --port-flow-control \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1
```

On a saved modern `Port`, `eee_enabled()` reads the reported IEEE 802.3az
Energy-Efficient Ethernet flag and `lldp_enabled()` reads the port's LLDP
enable setting. Port 1 in this archive reports EEE disabled and LLDP enabled.
Its adapter independently reports LLDP disabled, in which case Redfish
specifies that the port's LLDP setting is ignored. The example displays the
saved port setting. [DMTF Port v1.15.0](https://redfish.dmtf.org/schemas/v1/Port.v1_15_0.json)

```sh
moon run examples/port_speeds --frozen --target native -- --port-ethernet-settings \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1
```

`NetworkPort::port_maximum_mtu_bytes()` gives the largest MTU configurable on the legacy port. The archive's P9 reports 9000 bytes for this limit and 9216 bytes for its frame limit. On modern P1, `Port::max_speed_gbps()` gives the reported unidirectional maximum of 12.5 Gbit/s, alongside a current speed of 2.5 Gbit/s and a capability row listing 1, 2.5 and 10 Gbit/s. [Reported port limits](gofish/PUBLIC-EVIDENCE.md#reported-port-mtu-and-speed-limits)

For a saved NetworkAdapter, `port_aggregation()` reads its reported enable flag,
configured aggregate count, configured physical ports per aggregate and total
physical ports. `port_splitting()` reads the supported maximum number of subports
and the maximum per physical port. The scalar views preserve zero, false,
explicit null and omitted fields. The following mode reads one adapter record
directly. It does not enumerate ports or inspect network addresses.

The explicit adapter example also prints `adapter.sku()` verbatim as a quoted
string and `adapter.lldp_enabled()` as the adapter-wide LLDP setting reported
when the record was captured. Discovery and reachability are outside the scope
of this field. In the synthetic archive, A reports `"00-A07 "` and `false`;
B reports a null SKU and omits the LLDP flag.

The same mode displays `adapter.controllers()` in saved array order. Each
entry exposes its `FirmwarePackageVersion` and its own `ControllerCapabilities`.
`NetworkPortCount` reports physical ports and `NetworkDeviceFunctionCount`
reports physical functions. In the example, controller 0 reports firmware
`"02.10"`, two ports and zero functions. Controller 1 is an explicit null.

```sh
moon run examples/port_speeds --frozen --target native -- --adapter-capabilities \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A
```

To identify the firmware each embedded controller declares, select the adapter in a saved archive.

```sh
moon run examples/port_speeds --frozen --target native -- --controller-firmware-json \
  tools/fixtures/adapter-controller-firmware.json /redfish/v1/Chassis/demo/NetworkAdapters/A
```

Controllers 0 and 1 both report package `pkg-02`. Their `Links.ActiveSoftwareImage` keys select B (`02.20`) and A (`01.10`), respectively. Controller 2 declares only an associated image, and controller 3 reports only the package. The JSON keeps controller rows and associated images in declaration order. An omitted property stays omitted, and an explicit null or empty list stays visible.

The example matches each declared key exactly in this archive's `resources` table. A matching `SoftwareInventory` record yields its reported `Version`. Other capture results distinguish an absent key (`not_captured`), a saved error (`captured_error`), a different resource type (`wrong_type`), missing type evidence (`unverified_type`) and unreadable inventory metadata (`invalid_record`). These results describe the saved archive only. SDK consumers can read the declarations with `adapter.controller_firmware()`. [DMTF NetworkAdapter v1.14.0](https://redfish.dmtf.org/schemas/v1/NetworkAdapter.v1_14_0.json)

Run the [offline port speed example](../examples/port_speeds/main.mbt) with the saved dual-collection adapter.

```sh
moon run examples/port_speeds --frozen --target native -- \
  tools/fixtures/dimm-processors.json /redfish/v1/Chassis/enclosure/NetworkAdapters/basic
```

现代端口分别显示期望链路状态、实际链路报告、当前网络技术和本端口的健康状态。将示例命令末尾的 `basic` 换成 `peer`，可查看显式 null、未报告和未知文本的输出。

旧端口按技术条目列出整数 Mbps，现代端口按配置条目列出可含小数的 Gbps。示例分别显示每个端口报告的当前速率、能力清单和未采集成员。

On each legacy port, `status` exposes the reported `State`, `Health` and `HealthRollup`. `associated_network_addresses` contains the saved address strings in order, including duplicates. An omitted property returns `Missing` even when `LinkStatus` is present.
[Reported legacy port status and addresses](gofish/PUBLIC-EVIDENCE.md#reported-legacy-port-status-and-addresses)
[DMTF NetworkAdapter v1.14.0](https://redfish.dmtf.org/schemas/v1/NetworkAdapter.v1_14_0.json)

从 `client.network_adapters(chassis)` 取得网卡后，可调用 `adapter.ports(client)`
读取顶层 `Ports` 集合。链接缺失或为 null 时，`items` 返回 `Null`，不发请求；
已声明的链接须提供有效的 `@odata.id`。读取器跟随分页，直接使用内嵌端口，按链接获取
其余成员。成功项保留服务顺序；`failures` 以失败成员的 URI 或分页失败时的集合起始
URI 为键。旧版清单用 `adapter.network_ports(client)` 读取 `NetworkPorts` 集合。其 `NetworkPort` 记录保留物理端口号原文、链路状态和整数 Mbps。调用方分别选择新旧入口，两者各自保留可读成员顺序和失败 URI。
[新旧端口合成对照](gofish/PUBLIC-EVIDENCE.md#separate-network-adapter-port-collections)

旧端口的 `status` 读取本条记录中的运行状态、健康和汇总健康。`associated_network_addresses` 按归档顺序保留地址原文和重复项。即使端口报告了链路状态，缺失属性仍为 `Missing`。

The loopback test also starts at a chassis, reads its network adapters and
ports, then follows the port's advertised Ethernet interface link. It checks
the three resource URIs and the GET sequence for both clients.

合成回环测试还从机箱出发，逐层读取网卡、端口以及端口关联的以太网接口，
核对两个客户端返回的三个资源 URI 和实际 GET 顺序。

```sh
python3 -B tools/test_network_adapter_ports.py
```

`adapter.metrics(client)` reads just that adapter's declared NIC metrics.
CPU and host bus utilization remain separate from cumulative receive/transmit
bytes, multicast and unicast frames, and NC-SI bytes and frames. Counters are
signed 64-bit integer observations; the reader does not derive rates, sum or
subtract the traffic categories, read ports or functions, or reset counters.

`adapter.metrics(client)` 读取物理网卡自身明示的指标，区分 CPU、主机总线利用率、
收发字节、单播和组播帧以及 NC-SI 计数。不按计数计算速率或合并流量类别，不读取端口、
功能或执行重置。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-network-adapter-reported-metrics)

`adapter.network_device_functions(client)` reads the separately declared
network functions. A function's configured technology, advertised capabilities,
enabled/health and reported SR-IOV availability remain separate from physical
ports and PCIe functions. Source order, explicit null entries and unknown
capability names are preserved. The view and example do not decode or print
protocol configuration or credentials, and the reader never changes function
settings or fetches performance metrics implicitly.

`adapter.network_device_functions(client)` 只读取网卡明示的功能集合，分别报告配置类型、
能力、启用及健康状态和 SR-IOV 可用信息，不混用物理端口或 PCIe 功能。保留顺序、显式
空值和未识别的能力名称，不解析或展示协议配置与凭据，也不改设置、不自动读取指标。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#chassis-network-device-function-inventory)

### Saved network function capabilities as JSON

```sh
moon run examples/port_speeds --frozen --target native -- --function-capabilities-json \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

Select one saved `NetworkDeviceFunction` by its exact archive key. The command writes one JSON document with `schema_version` set to `1` and the following reported properties in `network_device_function`.

| Properties | Meaning |
| --- | --- |
| `VirtualFunctionsEnabled`, `MaxVirtualFunctions`, `VirtualFunctionAllocation` | Enable setting, supported maximum and allocated count, respectively |
| `NetDevFuncCapabilities`, `Ethernet.AdditionalProtocols` | Supported function types and the Ethernet hardware or firmware's additional supported protocols |
| `Ethernet.MTUSize`, `Ethernet.MTUSizeMaximum` | Hardware boot default and supported maximum, in bytes |
| `InfiniBand.MTUSize`, `InfiniBand.SupportedMTUSizes` | Configured MTU and ordered supported sizes, in bytes |
| `Limits` | Each row's reported `Direction` and its burst or sustained limits in bytes/s or packets/s, as named by each property |

The sample reports 6 allocated virtual functions with a maximum of 32. Ethernet reports a 1500-byte MTU and a 9000-byte maximum. InfiniBand reports 2048 bytes and lists its supported sizes separately. Missing properties are omitted. Explicit nulls, empty arrays and objects, duplicate array elements and null rows keep their positions or values. Counts, byte sizes and limits are JSON integers. Use an integer-aware reader for values above 2⁵³. Missing records, captured error responses and explicitly different resource types produce a nonzero exit and no JSON report.

### Reading individual saved network function fields

On a saved NetworkDeviceFunction, `assignable_physical_network_ports_count()`
reads the root `AssignablePhysicalNetworkPorts@odata.count` annotation for
assignable physical or aggregated `Port` resources. `assignable_physical_ports_count()`
reads the separate `AssignablePhysicalPorts@odata.count` annotation for legacy
`NetworkPort` resources. The legacy list was deprecated in v1.5.0. Each
accessor preserves zero, explicit null and absence. The synthetic function
below reports seven modern and zero legacy candidates with both lists empty.

```sh
moon run examples/port_speeds --frozen --target native -- --assignable-port-counts \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

On a saved function, `limits()` returns the reported `Limits` rows in order.
`Ingress` applies to received data and `Egress` to transmitted data. Each row
keeps the burst and sustained maxima in bytes per second and packets per
second. Unknown direction text, zero, null and omitted fields are preserved.

```sh
moon run examples/port_speeds --frozen --target native -- --function-limits \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

The saved function's `virtual_function_allocation()` reads its reported
allocation as an exact integer. This field was introduced in v1.11.0.
The example displays the allocation alongside the reported maximum and
enable flag. An omitted allocation prints `not reported`, an explicit JSON
null prints `null`, and a reported zero prints `0`. [DMTF NetworkDeviceFunction v1.11.1](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunction.v1_11_1.json)

```sh
moon run examples/port_speeds --frozen --target native -- --virtual-functions \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

On a saved network device function, `ethernet_additional_protocols()`
reads the Ethernet protocols its hardware or firmware reports supporting.
The example prints the original list in order, including repeated names
and unrecognized strings. It makes no claim about protocol use or discovery.
[DMTF NetworkDeviceFunction v1.11.1](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunction.v1_11_1.json)

```sh
moon run examples/port_speeds --frozen --target native -- --ethernet-protocols \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

For Ethernet, `ethernet_mtu()` reads two byte sizes from the selected
network device function. `MTUSize` is its hardware configuration at capture
time and serves as the driver's boot default. The operating system can
override it. `MTUSizeMaximum` is the maximum that the function reports
supporting. The sample below reports 1500 and 9000 bytes, respectively.
[DMTF NetworkDeviceFunction v1.11.1](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunction.v1_11_1.json)

```sh
moon run examples/port_speeds --frozen --target native -- --ethernet-mtu \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

For InfiniBand, `infiniband_mtu()` reads the configured `MTUSize` and
the reported `SupportedMTUSizes` list in bytes. The first synthetic
function reports 2048 configured and `[4096, null, 1024, 4096]` supported.
The example preserves both reports, including the order and duplicate entry.
Explicit null, omission and an empty list remain distinguishable.
[DMTF NetworkDeviceFunction v1.11.1](https://redfish.dmtf.org/schemas/v1/NetworkDeviceFunction.v1_11_1.json)

```sh
moon run examples/port_speeds --frozen --target native -- --infiniband-mtu \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

`function.assigned_port_uri()` shows its modern assignment declaration
without a request. For an explicit read, `function.assigned_port(client)`
fetches only that declared Port, which may represent a physical or
aggregated port. A missing or null link does not fall back to a legacy
assignment, the assignable list or a matching short identifier.

`function.assigned_port_uri()` 只显示明示的现代分配链接；调用 `assigned_port(client)`
才读取其指向的物理或聚合端口。没有有效声明时不向旧链接、可分配端口列表或短 ID 回退。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#network-function-declared-port-assignment)

`function.pcie_function_uri()` shows the independently declared PCIe
function association. An explicit `function.pcie_function(client)` call
reads exactly that resource, not its drive or reverse links. Equal
short IDs in network and PCIe collections do not establish an association.

网卡逻辑功能的 PCIe 关联另行按 `Links.PCIeFunction` 读取，不跟踪反向或磁盘链接；
不同集合内相同的短 ID 不能建立关联。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#network-function-declared-pcie-association)

A PCIe function can independently advertise network functions in
`Links.NetworkDeviceFunctions`. `pcie.network_device_function_uris()`
shows those declarations; `pcie.network_device_functions(client)` reads
the linked members in order and retains per-URI failures. This is a direct
link array, not the adapter's paginated collection or proof of a reciprocal
link. No reverse lookup or additional relationship is followed.

PCIe 功能也可独立声明关联的网络功能。读取的是直接链接数组，保留顺序和失败 URI，
不是网卡分页集合，也不证明存在反向关联。不会自动回读反向或其他关系。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#pcie-function-declared-network-devices)

`device.connected_pcie_ports(client)` reads only remote PCIe Port
resources explicitly declared in `Links.ConnectedPCIePorts`. These
associations are separate from the NIC port collection and preserve
full URIs and per-port failures. The read does not enumerate the
fabric or follow port metrics, switches or PCIe function links.

`device.connected_pcie_ports(client)` 只读取设备明示的远端 PCIe 端口，区别于网卡端口集合。
保留完整 URI 和各端口的失败，不枚举 fabric，也不继续跟踪交换机、PCIe 功能或端口指标。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#pcie-device-declared-remote-ports)

`device.slot()` reads embedded modern slot metadata even when the
device record's reported state is `Absent`. Slot type, service label, lane
limit and maximum generation describe the slot; negotiated generation
and lanes in use describe the separate device connection. No occupancy
or removal advice is inferred, and the deprecated chassis PCIeSlots
resource is not consulted.

`device.slot()` 读取已返回的 PCIeDevice 中的槽位信息，包括状态明确为 `Absent` 的位置。
槽位上限与设备已协商的规格和使用通道数分开，不推断占用或移除条件，不读取已弃用的机箱槽表。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#modern-pcie-device-slot-metadata)

`device.environment_metrics(client)` reads the PCIe card's separately
declared environment excerpts. Temperature and power are not derived
from negotiated lanes, slot data, the chassis or the remote port. Sensor
source URIs are retained without a sensor request.

`device.environment_metrics(client)` 只读取 PCIe 设备明示的环境摘录，温度、功率不从通道、
槽位、机箱或远端端口推算。保留原传感器 URI，不另行请求。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#pcie-device-reported-environment)

For one function, `function.metrics(client)` reads its explicitly declared
traffic and queue observations, not the whole adapter's. Total frames,
unicast and multicast frames, bytes, queue depth percentages, full queue
counts and empty flags retain separate values; zero, null and missing are
not interchangeable. Protocol-specific metrics remain raw and this read
does not follow the port or run a reset.

`function.metrics(client)` 单独读取该功能明示的收发量与队列指标，不用网卡总值代替。
分别保留帧、字节、队列深度百分比、满队列数和是否为空，不混淆零、空与未报告；
协议专有指标仍保留原文，不访问端口、不执行重置。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#network-function-reported-metrics)

`port.metrics(client)` reads the selected port's declared metrics, separate
from adapter and function totals. Its exact receive/transmit byte and error
counts describe what that port reports since reset. The reader does not
convert speed to traffic, open interface/protocol-specific resources or
reset the counters.

`port.metrics(client)` 只读取该端口明示的收发字节和错误计数，独立于网卡及功能总量。
不按链路速率推算流量，不访问接口或协议资源，不执行重置。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#physical-port-reported-metrics)

The same reading's `metrics.networking()` accessor decodes optional frame,
discard and receive frame-check-sequence (FCS) totals. Multicast, unicast and
broadcast counts are distinct, not summed or substituted for the total.
The accessor performs no request and validates these fields separately from
the port's byte and error totals. RDMA and protocol-specific data remain raw.

同一读数可用 `metrics.networking()` 单独解码可选帧、丢弃及接收帧校验错误计数。
组播、单播、广播分别保留，不合计或替代总量。子项解析失败不影响字节数与总错误数，
也不附加请求；RDMA 和协议专有字段仍保留原始数据。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#physical-port-networking-counters)

`metrics.pcie_metrics()` reads already reported outbound PCIe transaction
layer packet (TLP) counts and payload bytes, plus separately reported
credit and tag drop counts. Read, write and completion totals are not
substituted for general port traffic counters. The accessor never sends
a transaction, derives rates or requests any other resource.

`metrics.pcie_metrics()` 从已取得的端口指标读取 PCIe 读、写和完成事务的包数、负载字节，
以及报告的信用额度与标签不足丢弃数。不用这些数据替代通用端口流量，不发事务，不另行请求。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#physical-port-pcie-transaction-counters)

`metrics.pcie_errors()` separately reads reported PCIe reliability
counters, including error classes, recoveries, replays and timeouts.
These are not generic port RX errors, credit/tag drops or a diagnosed
root cause. Their validation is independent and performs no request.

`metrics.pcie_errors()` 独立读取 PCIe 错误、恢复、重放与超时计数，不混同通用接收错误
或信用与标签丢弃，不据此诊断根因，也不另行请求。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#physical-port-pcie-reliability-counters)

`metrics.transceivers()` exposes each reported transceiver in source order.
Aggregate RX input/TX output power stays in mW, bias in mA, and supply in V.
Wavelength is the device's text in nm when reported, not a converted number
or a guess based on the port type. No transceiver is fetched or recalculated
from lanes.

`metrics.transceivers()` 保留报告顺序与光收发模块原始量纲：mW、mA 和 V。
已报告的 nm 波长保留为原字符串，不根据端口类型推断；不访问模块或由通道重新计算总值。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-port-transceiver-totals)

`transceiver.by_lane()` reads that transceiver's own optional lane list
in reported order. Unsigned lane IDs belong to their owning transceiver;
the same ID on two entries does not link them. Missing IDs are not inferred
from array position. Per-lane mW and mA readings do not replace reported
transceiver totals, and are decoded separately with no request.

`transceiver.by_lane()` 按原顺序读取本模块的通道；相同通道号不跨模块合并，
缺失通道号不按数组位置猜测。通道的 mW、mA 独立于模块总值，解码时不请求设备。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#reported-port-transceiver-lanes)

`adapter.environment_metrics(client)` and `port.environment_metrics(client)`
read separately advertised temperature and power excerpts. The port can
report its own environment or an attached SFP's; the reader does not infer
which sensor made that measurement, substitute chassis values or combine
adapter and port readings. A sensor `DataSourceUri` is retained as metadata
and is not fetched.

网卡与物理端口各自读取明示的温度及功率摘录。端口可能报告自身或附接 SFP 的读数，
不猜测具体传感器，不用机箱或网卡数值代替。传感器 `DataSourceUri` 仅作元数据保留。
[离线验证与固定版本对照](gofish/PUBLIC-EVIDENCE.md#network-adapter-and-port-environment-metrics)

| Client method / 方法 | Explicit owner link / 显式来源链接 |
| --- | --- |
| `storage(system)` | ComputerSystem.Storage collection |
| `drives(storage.resource)` | Storage.Drives **array of links**, not a collection / 链接数组，不是集合 |
| `volumes(storage.resource)` | Storage.Volumes collection |
| `drive_volumes(drive.resource)` | Drive.Links.Volumes array of volume links / 磁盘声明的关联卷链接数组 |
| `volume_drives(volume.resource)` | Volume.Links.Drives, current member drives / 当前卷成员盘 |
| `volume_dedicated_spare_drives(volume.resource)` | Volume.Links.DedicatedSpareDrives, assigned dedicated spares / 此卷的专用热备盘 |
| `volume_controllers(volume.resource)` | Volume.Links.Controllers, the storage controllers associated with the volume / 此卷关联的存储控制器 |
| `ethernet_interfaces(owner)` | ComputerSystem or Manager.EthernetInterfaces collection |
| `network_adapters(chassis)` | Chassis.NetworkAdapters collection |
| `log_services(owner)` | ComputerSystem, Chassis or Manager.LogServices collection |
| `log_entries(service.resource)` | LogService.Entries collection |
| `update_service(root)` | ServiceRoot.UpdateService resource |
| `firmware_inventory(update)` | UpdateService.FirmwareInventory collection |
| `bios(system)` | ComputerSystem.Bios resource |

Each method returns `Field` around its result. Collection methods return arrays of
matching views. `update_service` returns a Resource; `bios` returns a Bios view.
An advertised link is followed even if its path is unconventional. Missing/null
links do not trigger a guessed URI, a fallback to a different model, or a request.
Malformed links, 403/404 and failed member GETs fail the whole method.

各方法在结果外保留三态；集合返回对应视图数组，update_service 返回 Resource，bios
返回 Bios。遵循显式链接而非惯例路径；缺失/null 不猜路径、不切换模型、不发请求。
畸形链接、403/404、任一成员读取失败均使整个方法失败。

For a system returned by `client.list_systems(root)`, call `system.storage(client)`
to obtain a `TypedCollection[Storage]`. Check `failures` even when `items` contains
readable subsystems. The method follows the declared collection link, its pages and
members. Disk and volume reads are separate calls. A missing or null system link
requires zero reads. An advertised empty collection requires one read. Both yield
`Null` items and an empty failure map.

同一系统可以声明多套存储。示例先列出可读子系统和失败 URI，再从磁盘柜读取直接声明的
`Drives`，或从 RAID 阵列读取卷、成员盘、热备盘和控制器。原有严格入口
`client.storage(system.resource)` 在成员读取失败时抛错。
[Two-page storage inventory](gofish/PUBLIC-EVIDENCE.md#system-storage-inventory)

For each readable subsystem, `storage.drives(client)` reads its top-level
`Drives` array. `items` keeps readable drives in declaration order and
`failures` records each failed URI. Missing, null or empty declarations yield
`Null` items, an empty failure map and zero reads. The existing strict
`client.drives(storage.resource)` stops at the first failed drive.

磁盘柜直连盘和卷成员盘分别由子系统的 `Drives` 与卷的 `Links.Drives` 声明。
调用方可在磁盘柜下报告单盘的失败 URI，并继续读取其他子系统的卷。
[Direct storage drive comparison](gofish/PUBLIC-EVIDENCE.md#direct-storage-drives)

From a drive returned by `client.get(drive_uri).drive()`, read
`drive.capacity_bytes`, `drive.block_size_bytes()`, `drive.capable_speed_gbps()`
and `drive.negotiated_speed_gbps()`. Then call `drive.volumes(client)`.
Its `items` holds the readable volumes in advertised order, including repeated
links. Inspect `failures` for errors keyed by the advertised volume URI.
An absent association or empty array yields `Null` items and no requests.
For strict traversal, `client.drive_volumes(drive.resource)` fetches each
distinct URI once, stops on the first error and distinguishes `Missing`,
`Null` and `Value([])`. The association includes member volumes and volumes
served by this drive as a dedicated spare. [DMTF Drive v1.22.0](https://redfish.dmtf.org/schemas/v1/Drive.v1_22_0.json)

取得磁盘并读取容量、块大小和两种速率后，可用 `drive.volumes(client)` 查看磁盘声明的关联卷。
可读卷按声明顺序保存在 `items` 中，失败项可用卷 URI 在 `failures` 中查找。
关联既可来自成员盘，也可来自专用热备盘。[离线示例与验收](gofish/PUBLIC-EVIDENCE.md#offline-drive-associated-volumes)

To inventory a RAID volume, read the two roles separately. The volume declares
its current members in `Links.Drives` and the dedicated spares assigned to it
in `Links.DedicatedSpareDrives`. Each result keeps its own ordered drives and
failure map. A failed disk appears under its advertised URI in the corresponding
role. An absent or empty role issues no drive GETs. Read `volume.controllers(client)`
for the associated storage controllers in declared order. Its failure map is
independent of the two drive results. The controller's `status.health` describes
the controller itself and `status.health_rollup` includes dependent resources.
[Swordfish Volume v1.10.2](https://redfish.dmtf.org/schemas/swordfish/v1/Volume.v1_10_2.json) · [DMTF StorageController v1.11.0](https://redfish.dmtf.org/schemas/v1/StorageController.v1_11_0.json)

```mbt nocheck
let volume = client.get(volume_uri).volume()
let members = volume.drives(client)
let spares = volume.dedicated_spare_drives(client)
for (role, result) in [("member", members), ("dedicated spare", spares)] {
  for drive in result.items.value().unwrap_or([]) {
    let capacity = drive.capacity_bytes.value().map(n => n.to_string()).unwrap_or("unknown")
    let block = drive.block_size_bytes().value().map(n => n.to_string()).unwrap_or("unknown")
    println("\{role} \{drive.resource.uri} capacity_bytes=\{capacity} block_size_bytes=\{block}")
  }
  if result.collection_error() is Some(error) {
    println("\{role} \{error.to_string()}")
  }
}
let controllers = volume.controllers(client)
for c in controllers.items.value().unwrap_or([]) {
  let model = c.model.value().unwrap_or("unknown")
  let firmware = c.firmware_version.value().unwrap_or("unknown")
  let health = match c.status {
    Value(status) => status.health.value().unwrap_or("unknown")
    _ => "unknown"
  }
  println("controller \{c.resource.uri} model=\{model} firmware=\{firmware} health=\{health}")
}
if controllers.collection_error() is Some(error) {
  println("controller \{error.to_string()}")
}
```

从 RAID 卷出发，可分别读取成员盘和专用热备盘的容量、块大小及失败 URI。
要从某块盘返回它关联的卷，继续调用 `drive.volumes(client)`。[双向离线用例](gofish/PUBLIC-EVIDENCE.md#offline-raid-volume-drive-roles)
同一卷的 `controllers(client)` 可读取控制器型号、固件和自身健康状态，单个控制器的错误归到其 URI。[控制器离线用例](gofish/PUBLIC-EVIDENCE.md#offline-raid-volume-controllers)

For an inventory that needs readable adapters even when a member is
unavailable, call `chassis.chassis_info().network_adapters(client)`. Its
`TypedCollection[NetworkAdapter]` keeps successful adapters in service order.
Check `failures` for member URIs and HTTP errors. If a later collection page
fails, the initial collection URI identifies that failure. An absent or null
`NetworkAdapters` link yields `Null` items and an empty failure map without a GET.
The existing `client.network_adapters(chassis)` raises on the first failed GET.
[DMTF Chassis v1.28.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_28_0.json)

盘点时如需保留成功读取的网卡，可调用 `chassis.chassis_info().network_adapters(client)`。
返回的 `items` 保留服务公布的顺序。`failures` 以失败网卡的 URI 为键，分页出错时以
集合起始 URI 为键。集合链接缺失或为 null 时，`items` 为 `Null`，失败表为空，
不发集合请求。原有 `client.network_adapters(chassis)` 在首个 GET 失败时抛错。

```sh
python3 -B tools/test_chassis_network_adapters.py
```

`drives` validates all supplied links, deduplicates them in first-seen order, and
checks `max_members` before any GET. Its member reads share one total-byte budget
and operation timeout. Collections such as log entries share those budgets across
all pages and member GETs, with page and unique-member limits. These APIs deliberately
do not fetch child collections recursively. A separate explicit method call starts
a new budget, just like the first-phase APIs; an application's entire multi-call
scan needs its own outer deadline/collection policy. The Client methods in the
table return all results or fail as a unit.

磁盘链接先全部验证、按首次出现顺序去重并检查成员上限，再开始 GET；所有成员共用累计
字节预算和操作时限。日志等集合的全部分页与成员 GET 也共享预算，同时受页数及唯一成员
上限约束。API 不自动递归读取子集合。与第一阶段相同，新的显式方法调用有独立预算；
应用若串联整次资产扫描，应另设外层截止时间及采集策略。表中的 Client 方法单次调用返回
完整结果或整体失败。

Use `storage.volumes(client)` to read the advertised collection as
`TypedCollection[Volume]`. Read `items` for successful volumes and inspect
`failures` even when `items` has a value. A member failure is keyed by its URI,
and a page failure by the initial collection URI. The reader retains service
order and uses the existing path, page, member, byte and deadline checks.

`storage.volumes(client)` 按显式链接读取卷集合，返回 `TypedCollection[Volume]`。
从 `items` 取已读卷，即使有结果也应检查 `failures`。成员失败按该成员 URI 记录，分页
失败按集合起始 URI 记录。读取保留服务顺序，并沿用路径、页数、成员数、字节及时限检查。

Storage and SimpleStorage are not merged. Other port fields,
network functions, additional IP address fields, VLAN models, update actions, BIOS SettingsObject and attribute
registries remain raw/unmodeled. `Updateable`, `InterfaceEnabled` and log capability fields
describe reported state, not authorization. Firmware update, BIOS PATCH, log clearing,
network changes and other controls are not implemented.

`resource.simple_storage()` now exposes Devices, nullable exact UInt64 CapacityBytes,
selected Status strings, OData/OEM and UefiDevicePath. Null device members become zero structs;
nil and empty device lists stay distinct. `get_simple_storage` and
`list_referenced_simple_storages` use bounded direct and shared collection readers.
`simple.chassis(client)` and `simple.storage(client)` follow only their independent Links,
returning existing selected ChassisInfo/Storage views, with empty links yielding Null and no
GET. This is not complete Chassis/Storage model parity or a storage mutation API. See
[batch 43](gofish/READONLY-43.md).

Storage 不与 SimpleStorage 合并；其余端口字段、网络功能、其他 IP 地址字段、VLAN 模型、更新动作、
BIOS SettingsObject 和属性注册表尚无专用解析。Updateable 等标志是设备报告状态，不代表
当前账户权限。不实现固件更新、BIOS PATCH、清日志或网络修改。
resource.simple_storage() 现提供 Devices、精确可空 UInt64 容量、选定 Status 字符串、
OData/OEM 和 UefiDevicePath。null 设备成员按零结构处理，nil 与空设备列表保持独立。
直接 GET 与集合复用有界读取器；simple.chassis(client) 和 simple.storage(client) 仅跟随
各自独立链接，返回既有选定视图，空链接为 Null 且不请求。不代表完整 Chassis/Storage
模型一致或提供存储写操作，详见[批次 43](gofish/READONLY-43.md)。

```sh
moon run examples/extended --target native
# Authorized target only; same optional session environment as examples/hardware
# 仅限已授权目标；可选认证环境与 hardware 示例相同
moon run examples/extended --target native -- https://authorized-bmc.example.invalid
python3 tools/test_extended.py
```

The example defaults to offline synthetic resources. Its live mode prints counts
and missing/null/present markers only: never log messages, arguments, MACs, serials,
BIOS attributes or raw JSON. It reads current BIOS attributes, not pending settings.
Protect raw resources and log text as private data before sharing them.
示例默认离线；联网模式仅输出数量及缺失/null/存在状态，不输出日志正文、参数、MAC、
序列号、BIOS 属性或 JSON。只读当前 BIOS，不读待应用设置。分享前须审查和脱敏原始数据。

The comparison adds 23 hash-pinned, unchanged DMTF rack-mount files (30 including
baseline discovery) for Ethernet interfaces, logs, firmware and BIOS. The pinned
sample advertises SimpleStorage, not Storage, and lacks NetworkAdapters; a separate
26-route synthetic graph covers Storage/Drives/Volumes, NetworkAdapters, defined
fields in every new family and paginated logs. Each client is checked independently
against fields extracted from the original inputs. GoFish defaults do not prove
Missing/Null equivalence. Local mocks additionally test absent/null/empty links,
drive deduplication, malformed/unsafe links, 403/404 and shared traversal limits.

对照新增 23 个固定哈希、未修改的 DMTF 文件，连同基础发现共 30 个，覆盖网络接口、日志、
固件和 BIOS。该样例只有 SimpleStorage 而无 Storage，也没有 NetworkAdapters；独立的
26 路由合成图覆盖存储/磁盘/卷、适配器、所有新增资源的选定字段及日志分页。两个客户端
分别对照原始输入提取的字段，不以 GoFish 默认值证明三态语义等价。本机 mock 另测链接
三态/空值、磁盘去重、畸形/危险链接、403/404 及共享遍历预算。尚无真实 BMC 验证。


### Firmware and software versions / 固件与软件版本

From the service root, `client.update_service(root)` reads the advertised service.
Pass it to `client.list_firmware_inventory(update)` or `client.list_software_inventory(update)`.
Both follow the selected collection's pages and return readable items in service order.
Inspect `failures` for a failed member URI or the initial collection URI for a page error.
The existing `client.firmware_inventory(update)` raises the first member error.

For a saved firmware entry, `item.size_bytes()` returns the reported image size
as an exact `Int64` in bytes. `item.write_protected()` and
`item.reset_required_on_update()` each expose a separate observation. Inspect
the `Field` before using either value: only an explicit `Value(false)` reports
false. The write-protection flag describes the image; authorization is separate.

`size_bytes()` 保留零字节和原始整数精度。写保护、更新时需要复位两项分别保留
真、假、空值和缺失；未报告时，能否写入及是否需要复位均无法由该字段判断。
[合成用例与固定 GoFish 对照](gofish/PUBLIC-EVIDENCE.md#reported-firmware-size-and-protection)

Read `item.additional_versions()` for the reported boot parameters, bootloader,
factory configuration, kernel, microcode and OS distribution strings. Each field
has its own presence state. `oem` retains the vendor's JSON value. The image's
primary `item.version` is read separately.

`additional_versions()` 读取条目声明的附加版本，保留字符串中的空格、前导零和各字段的空值。
主版本始终来自顶层 `Version`。[合成归档与固定 GoFish 对照](gofish/PUBLIC-EVIDENCE.md#reported-additional-software-versions)

Use `item.release_date()` and `item.release_type()` to read a saved entry's
release date and classification. The date string retains the reported time,
fractional seconds and offset. An explicit `Other` classification, an empty
string, null and an omitted field remain distinguishable.

`release_date()` 和 `release_type()` 原样返回当前条目报告的发布日期和类型。版本号或启用状态
都不会补出缺失值。[固定版本对照与合成归档](gofish/PUBLIC-EVIDENCE.md#reported-firmware-release-date-and-type)

For a saved firmware or software entry, `item.active()` is the reported in-use
flag and `item.staged()` is the reported readiness for activation. Each can be
true, false, null or omitted independently. These are image-level observations.
`item.version_scheme()` returns the scheme as reported, including unfamiliar
strings. Reading it leaves `version` untouched.

`active()` 表示服务报告正在使用该镜像，`staged()` 表示已准备激活。两者可同时为真；
各条目独立保留显式假值、空值和缺失。`version_scheme()` 原样返回声明的版本格式。
[同名同版本条目的合成对照](gofish/PUBLIC-EVIDENCE.md#reported-firmware-state-and-version-scheme)

Each item exposes `version` and `status`. Its `related_item_links()` returns the declared
resource paths in order without fetching them. It preserves missing, null and empty
lists and uses the SDK's origin-relative URI rules, which exclude fragments.
Call `item.related_item(client)` to read those paths one hop as generic
`Resource` values. Inspect `items` for readable targets in declaration order
and `failures` for the failed URIs. An omitted, null or empty declaration makes
no requests and returns `items = Null` with an empty failure map. Use
`related_item_links()` when you need to distinguish those three input states.
Run `moon run examples/version_inventory --frozen --target native` for an offline report.

To resolve the declared components from the [saved firmware archive](../tools/fixtures/firmware-related-items.json), run

```sh
moon run examples/version_inventory --frozen --target native -- --archive tools/fixtures/firmware-related-items.json
```

Images A and B both report version `2.8`. A reports `Active=true` and `Staged=false`.
Its adapter and manager are present in the archive. A third declared URI is missing
from the capture and appears as a separate 404. B reports `Active=false` and
`Staged=true` and omits `RelatedItem`. Each flag describes the image that reported it.

To see where one saved image was reported running or staged, select its exact key in the [synthetic controller firmware archive](../tools/fixtures/adapter-controller-firmware.json).

```sh
moon run examples/version_inventory --frozen --target native -- --target-stages-json \
  tools/fixtures/adapter-controller-firmware.json /redfish/v1/UpdateService/FirmwareInventory/A
```

In `by_target`, system A appears in `ActiveTargets`, B in `StagedTargets`, C only in `RelatedItem` (applicable), and D in both stage lists. The report groups declarations by exact key within the selected image. Target bodies are optional. The `declarations` object retains list order, duplicates, explicit empty lists and any captured nulls. A missing property is omitted. The schema defines both stage lists as arrays. Image B in the same archive reports global flags alone and produces an empty target index.

The SDK methods `image.active_target_uris()` and `image.staged_target_uris()` read the two lists under `Links`. The existing `image.related_item_links()` reads root `RelatedItem`. The example requires a saved `SoftwareInventory` type and keeps the image-wide `Active` and `Staged` flags in `image_flags`, including when they disagree with a target declaration. [DMTF SoftwareInventory v1.12.0](https://redfish.dmtf.org/schemas/v1/SoftwareInventory.v1_12_0.json)

To look up one device across saved images, pass its exact resource key in the same archive.

```sh
moon run examples/version_inventory --frozen --target native -- --images-for-target-json \
  tools/fixtures/adapter-controller-firmware.json /redfish/v1/Systems/A
```

For system A, `by_image` contains three image keys. Image A declares `ActiveTargets` and `RelatedItem` (running and applicable), C declares `StagedTargets` (staged), and D declares only `RelatedItem` (applicable). Each matching list appears once per image. The lookup uses only captured records with an explicit `SoftwareInventory` type and needs no target body. An empty `by_image` means the archive contains no matching declaration in those records. Image-wide flags and record order play no part in the lookup.

按设备归档键反查时，`by_image` 分别列出每个镜像对该设备的声明。同一镜像可以同时出现运行、暂存和适用关系。空结果只说明这份归档里没有匹配的声明。

从服务根读取已声明的 UpdateService，再选择固件或软件集合。两个部分读取入口独立分页；
成员 404 按其 URI 记录，其余条目按声明顺序保留。可直接显示版本、状态及关联资源路径。
关联链接沿用 SDK 的路径校验，显示时不读取目标。原严格固件入口仍在成员出错时抛错。
`item.related_item(client)` 可读取条目明确声明的部件。成功目标保留声明顺序，失败按 URI 单独记录；
固件同名同版本也不会共享关联。[合成归档与固定 GoFish 对照](gofish/PUBLIC-EVIDENCE.md#firmware-relateditem-targets)

## Ethernet configuration reads (Unreleased) / 以太网配置读取（未发布）

`resource.ethernet_interface()` and `client.ethernet_interfaces(owner)` now expose
`dhcpv4`, `dhcpv6`, `stateless_address_auto_config`, `name_servers`,
`static_name_servers`, `auto_neg`, `ethernet_interface_type`, `ipv6_default_gateway`,
`ipv6_enabled`, `routing_scope`, `team_mode` and `uefi_device_path`.
DHCPv4/DHCPv6/SLAAC use typed nested views; each contains `json` and Field-valued
properties. For example, `interface.dhcpv4.value()` returns an optional
`DHCPv4Configuration`; inspect `dhcp_enabled` without treating Missing or Null as false.

上述字段可通过原有接口读取路径获取；嵌套配置保留原始 JSON 与 Field 三态。读取
`interface.dhcpv4.value()` 后可查看 `dhcp_enabled`，不要把缺失/null 当成 false。
DNS 数组保留顺序、重复和空数组；不解析 DNS、不验证 IP、不推断 IPv6Enabled 或 TeamMode。
配置读取不会执行 Update。网络地址属于调用方数据。扩展配置示例只输出存在性和数量，离线硬件示例使用文档保留地址。

See [the complete added-field list and differential evidence](gofish/READONLY-02.md).
Missing/null/defaults and null DNS members still differ from GoFish. This is not full
EthernetInterface/address/VLAN/update support; those gaps remain in the item matrix.
详见字段清单与差分证据；缺失/null/默认值及 DNS null 成员仍有差异，地址/VLAN/写入等
能力继续保留在矩阵中，未冒称完整 EthernetInterface 一致。


## PCIe inventory (Unreleased) / PCIe 清单（未发布）

Use `resource.pcie_device()` / `.pcie_function()` for typed device/function metadata.
`client.system_pcie_devices(system)` and `system_pcie_functions(system)` read the system's
explicit top-level arrays. `client.chassis_pcie_devices(chassis)` prefers the collection
then legacy links; `client.pcie_functions(device.resource)` prefers nonempty legacy links
then the collection. `client.pcie_function_device(function.resource)` reads the advertised
parent only. No path is guessed or topology automatically recursed.

设备/功能视图包含选定资产、PCI 标识、总线位置字符串、功能类型/协议、健康和接口代际。
五条入口按显式数组/集合/单链接读取；机箱与设备的来源优先级不同，详见
[PCIe 范围、实测及限制](gofish/READONLY-03.md)。不猜路径、不自动递归，不把 ReadyToRemove
等状态当作操作授权。lane 和 FunctionId 使用既有非负 Int32，默认值与厂商宽松转换差异
汇入[集中决策](gofish/DECISIONS.md)，不宣称完整 PCIe/GoFish 一致。

Use `chassis.chassis_info().pcie_devices(client)` when a device inventory
must retain readable members after a 404. The result keeps devices in service
order. Check `failures` for a missing member's URI or for the initial collection
URI if a page failed. The top-level `PCIeDevices` collection has priority even
when its GET fails. With no advertised collection, the reader follows the
validated `Links.PCIeDevices` array. A chassis advertising neither source
returns `Value([])` without a GET. An advertised empty collection returns
`Null` items after its GET. If every linked device returns 404, `items` is also
`Null` and `failures` identifies the unavailable devices.
[DMTF Chassis v1.28.0](https://redfish.dmtf.org/schemas/v1/Chassis.v1_28_0.json)

如需在设备返回 404 时保留其他 PCIe 设备，可调用
`chassis.chassis_info().pcie_devices(client)`。结果按服务顺序保留成功项。
`failures` 以失败成员的 URI 为键，分页出错时以集合起始 URI 为键。
顶层 `PCIeDevices` 优先，读取出错时仍由该集合报告失败。缺少集合链接时，
读取器逐项读取已校验的 `Links.PCIeDevices`。两种来源均未声明时，返回
`Value([])`，不发 GET。已声明的空集合经一次 GET 后返回 `Null`。若所有已声明
的设备均返回 404，`items` 也为 `Null`，此时 `failures` 列出失败设备。
`client.chassis_pcie_devices(chassis)` 仍在遇到首个失败的成员 GET 时抛错。

```sh
python3 -B tools/test_chassis_pcie_devices.py
```

Use `device.pcie_functions(client)` to keep readable functions in service order
when some members fail. A member 404 is keyed by the function URI. A page 404
is keyed by the initial collection URI and retains functions from earlier pages.
If no functions were read, `items` is `Null`. The reader uses the top-level
`PCIeFunctions` collection whenever advertised, including when it is empty or
unavailable. Only a device without a collection link uses `Links.PCIeFunctions`.
The schema deprecated that array in v1.4.0 in favor of the collection. This
reader uses the replacement as its precedence rule. The schema describes the
properties without specifying a client lookup algorithm.
[DMTF PCIeDevice v1.21.0](https://redfish.dmtf.org/schemas/v1/PCIeDevice.v1_21_0.json)

GoFish v0.27.0 reads a nonempty legacy array first. The original strict
`client.pcie_functions(device.resource)` follows that order and raises the first
member error. The comparison uses different reachable functions in the two
sources to verify each reader's selection.
[GoFish PCIeDevice.PCIeFunctions](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciedevice.go#L350-L358)

设备功能清单可调用 `device.pcie_functions(client)`。成功项按服务顺序返回，成员
404 记在功能 URI 下，分页 404 记在起始集合 URI 下，并保留前页成功项。
没有成功项时，`items` 为 `Null`。DMTF 自 v1.4.0 起弃用旧数组，由顶层集合取代。
新入口据此优先采用集合，集合为空或出错时也只访问这一来源。若设备没有集合链接，
则读取旧数组。GoFish v0.27.0 和原有严格入口均优先读取非空旧数组；原有入口遇到
首个成员错误即抛出。

```sh
python3 -B tools/test_pcie_device_functions.py
```

For a function returned by `device.pcie_functions(client)`, call `func.drives(client)`
to read its declared `Links.Drives`. Readable drives remain in link order. An
unavailable drive is recorded by its URI in `failures`. Missing, null or empty
associations return `Null` items and an empty failure map without fetching a drive.
The snapshot example uses the drive URIs to identify the same disks in its RAID volume.

从设备取得 PCIe 功能后，调用 `func.drives(client)` 读取 `Links.Drives` 声明的磁盘。
成功项按链接顺序返回，失败项按磁盘 URI 记录。关联缺失、为 null 或为空时不发起磁盘读取。
内存清单示例按 URI 将这些盘与 RAID 卷成员对应起来。

To inspect a saved PCIe function's declared storage controllers, select its exact key in the [synthetic controller archive](../tools/fixtures/controller-inventory.json).

```sh
moon run examples/hardware --frozen --target native -- --pcie-controllers-archive \
  tools/fixtures/controller-inventory.json /redfish/v1/Chassis/shelf/PCIeDevices/card/PCIeFunctions/0
```

The first declaration selects slot 0 of the saved Storage record's `StorageControllers` array. Its local `MemberId` is `"01"`. The third declaration selects a standalone `StorageController` by exact archive key. Uncaptured records and absent slots appear as unknown in their declared positions. The example requires explicit resource types and reads no other devices. [DMTF PCIeFunction v1.7.0](https://redfish.dmtf.org/schemas/v1/PCIeFunction.v1_7_0.json) · [Lenovo XCC2 embedded reference example](https://pubs.lenovo.com/xcc2-restapi/function_server_pcie_devices_get)

`func.storage_controller_references()` returns the saved declaration strings in order. `storage.embedded_controller_at(index)` reads one saved row by its zero-based position. GoFish v0.27.0 decodes the declared strings and its getter returns standalone `StorageController` objects. The local example resolves the one documented fragment shape from saved JSON. [Pinned GoFish getter](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/pciefunction.go#L299-L302)

可按选定 PCIe 功能的声明顺序查看控制器。内嵌引用按已保存数组的下标取值，独立引用按归档键读取；无法确认的项显示为未知，其余项仍照常显示。

For partial system inventory, call `system.system_info().pcie_devices(client)`
or `system.system_info().pcie_functions(client)`. Each reads the selected
top-level array of resource links. Within the read budgets, each occurrence is
read in array order, including duplicates. A member 404 leaves the other readable items in order
and records the status under that member's URI. A missing, null or empty array
returns `Null` items and an empty failure map without a member GET. Other PCIe
arrays and related chassis links are separate navigations.
[DMTF ComputerSystem v1.27.0](https://redfish.dmtf.org/schemas/v1/ComputerSystem.v1_27_0.json)

The original `client.system_pcie_devices(system)` and
`client.system_pcie_functions(system)` preserve `Missing`, `Null` and
`Value([])`, read a repeated URI once and raise the first member error.
GoFish v0.27.0 exposes partial results for both top-level arrays.
[GoFish ComputerSystem methods](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/computersystem.go#L1512-L1520)

需要系统清单的部分结果时，可在 `system.system_info()` 上调用 `pcie_devices(client)`
或 `pcie_functions(client)`。读取器在既有资源预算内按所选顶层数组的顺序逐项读取，保留重复项；
成员 404 记在该 URI 下，其余成功项仍按原序返回。数组缺失、为 null 或为空时，
不发成员 GET，返回 `Null` 和空错误映射。同时声明的另一个数组或机箱链接由各自的
入口读取。原有严格入口保留字段三态、重复 URI 去重和首个成员错误即抛出的行为。

```sh
python3 -B tools/test_system_pcie.py
```


## Boot and Secure Boot (Unreleased) / 启动配置与安全启动（未发布）

`resource.boot()` returns Field[Boot] for nested ComputerSystem.Boot. BootOrder and
AliasBootOrder retain order/duplicates, and override/next/retry/fault/trusted-module
policy strings remain reported data. `resource.boot_option()`, `.secure_boot()`,
`.secure_boot_database()` and `.signature()` expose selected resource metadata.
`client.boot_options(system)`, `secure_boot(system)`, `secure_boot_databases(secure.resource)`
and `signatures(database.resource)` follow only the advertised links, one bounded call
at a time. SecureBootCurrentBoot and SecureBootEnable are separate current/next values.

`resource.boot_option()` also exposes OData/OEM and RelatedItemCount with the fixed 64-bit Go
int zero default. `client.get_boot_option(uri)` and `list_referenced_boot_options(uri)` use
bounded typed readers. `option.related_item(client)` follows only the top-level RelatedItem
links in order with duplicates and partial failures, while the existing `client.boot_options`
Field signature is unchanged. BootOption.Update remains unmapped. See [batch 39](gofish/READONLY-39.md).

resource.boot_option() 同时提供 OData/OEM 和 RelatedItemCount，缺失/null 按固定 64 位 Go int
零值处理。直接 GET 与集合复用有界读取器；related_item 按顶层链接顺序保留重复和部分失败，
原 client.boot_options 签名不变。BootOption.Update 未映射，详见[批次 39](gofish/READONLY-39.md)。

`resource.secure_boot()` also exposes OData/OEM and all three enum types with nine constants.
`client.get_secure_boot(uri)` and `list_referenced_secure_boots(uri)` provide bounded typed reads.
`boot.secure_boot_databases(client)` adds a typed collection view while the legacy Field method
remains unchanged. Current and next boot state stay distinct. Update and ResetKeys are not
implemented. See [batch 40](gofish/READONLY-40.md).

resource.secure_boot() 同时提供 OData/OEM、三个枚举类型和九个常量，直接 GET 与集合复用
有界读取器；secure_boot_databases 新增类型化集合视图，旧 Field 方法不变，当前与下次启动
状态不合并。Update 和 ResetKeys 未实现，详见[批次 40](gofish/READONLY-40.md)。

`resource.secure_boot_database()` also exposes OData/OEM and two reset enum constants.
`get_secure_boot_database` and `list_referenced_secure_boot_databases` reuse bounded readers;
`database.certificates(client)` and `database.signatures(client)` follow only their own
explicit links with partial results. Entity and raw response bytes remain on `.resource`.
ResetKeys, AddCertificate and AddSignature are not implemented. See [batch 41](gofish/READONLY-41.md).

resource.secure_boot_database() 同时提供 OData/OEM 和两个重置枚举常量，直接 GET 与集合
复用有界读取器。database.certificates(client) 和 database.signatures(client) 仅跟随各自
显式链接并保留部分结果；Entity 和独立响应字节仍由 resource 提供。ResetKeys、
AddCertificate、AddSignature 未实现，详见[批次 41](gofish/READONLY-41.md)。

`resource.signature()` also exposes OData/OEM and the UEFI registry constant.
`get_signature` and `list_referenced_signatures` use the bounded direct and shared collection
readers. Independently fetched bytes remain available through `.resource.raw_data()`.
Signature contents are returned as caller data without verification, decoding, installation
or authentication use. See [batch 42](gofish/READONLY-42.md).

resource.signature() 同时提供 OData/OEM 和 UEFI 注册表常量，直接 GET 与集合复用有界读取器。
独立响应字节由 resource.raw_data() 保留。签名内容仅作为调用方数据返回，不验证、解码、安装
或用于认证，详见[批次 42](gofish/READONLY-42.md)。

五个视图和四条导航沿用 Field 与原始 JSON；当前与下次安全启动状态不合并。BootOrder
不重排 BootOptions 集合，HTTP/UEFI 路径和签名不被执行、下载或验证。只读取当前 Boot，
不自动读取/应用 Settings。不提供启动设置、密钥重置或证书登记。
See [exact fields, limits and differential evidence](gofish/READONLY-04.md) and
[the related upstream issues](gofish/ISSUES.md). Full models and compatibility decisions
remain open; raw annotation retention does not imply a typed ExtendedInfo API.


## Task inventory (Unreleased) / 任务清单（未发布）

Read `client.task_service(client.service_root())`, then `client.tasks(service.resource)`
when the service is present. `resource.task_service()` and `.task()` decode the selected
views. Task.messages contains typed Message values with raw JSON. Call
`client.sub_tasks(task.resource)` or `client.task_created_resources(task.resource)`
explicitly to inspect linked children or already-created resources. The latter returns
Resource because created objects can have different types.

`resource.task_service()` also exposes OData/OEM metadata and both overwrite-policy constants.
`client.get_task_service(uri)` and `list_referenced_task_services(uri)` provide bounded typed
reads. `service.tasks(client)` returns the shared TypedCollection with items and per-URI failures,
while the existing `client.tasks(resource)` Field signature is unchanged. Legacy Int32 and Field
defaults remain explicit. Update and DeleteAllCompletedTasks are not implemented. See
[batch 36](gofish/READONLY-36.md).

resource.task_service() 同时提供 OData/OEM 和两个覆盖策略常量，直接 GET 与服务集合复用
有界读取器。service.tasks(client) 返回共享 TypedCollection，原 client.tasks(resource) Field
签名不变；旧 Int32 和 Field 默认值明确保留。Update 和 DeleteAllCompletedTasks 未实现，详见
[批次 36](gofish/READONLY-36.md)。

`resource.task()` also exposes OData/OEM, all 13 TaskState constants and non-secret Payload
metadata. `client.get_task(uri)` and `list_referenced_tasks(uri)` provide bounded typed reads.
`task.sub_tasks(client)` and `task.created_resources(client)` return shared TypedCollection
results while the legacy Field methods remain unchanged. HTTPHeaders and JSONBody stay outside
the typed Payload to avoid credential exposure. See [batch 37](gofish/READONLY-37.md).

resource.task() 同时提供 OData/OEM、全部 13 个 TaskState 常量及非秘密 Payload 元数据。
直接 GET 与集合复用有界读取器；task.sub_tasks(client) 和 created_resources(client) 返回共享
TypedCollection，旧 Field 方法不变。HTTPHeaders 和 JSONBody 可能含凭据，不进入类型化
Payload，详见[批次 37](gofish/READONLY-37.md)。

任务服务发现沿 ServiceRoot.Tasks；任务状态、进度和消息分别保留，不从严重程度推导
TaskStatus。子任务不递归，已创建资源不猜类型。数量字段沿用非负 Int32，未做 0–100
schema 范围或交叉字段校验，不轮询 monitor、不回放 Payload、不执行解决步骤。
See [field scope and differential evidence](gofish/READONLY-05.md). Generic per-property
ExtendedInfo and TaskMonitor/control lifecycle remain unimplemented. Message and task
raw data remain caller-owned and may contain private values; the offline example prints
only synthetic presence/counts.


## Certificate inventory (Unreleased) / 证书清单（未发布）

`resource.certificate()` exposes selected metadata and Field[CertificateIdentifier]
issuer/subject values. Discover `client.certificate_service(root)`, then
`certificate_locations(service)` and `certificate_location_certificates(locations)`;
the first two return Resource. `client.certificates(owner)` reads top-level collections,
`boot_certificates(system)` reads only Boot.Certificates, and
`certificate_subjects(certificate.resource)` follows Links.Subjects once.

证书视图保留正文、格式、用途、指纹、身份和有效期字符串；不进行密码学或信任判定。
顶层与 Boot 集合不混用，导航不递归，未引入登记、续期、替换或信任安装。原始存在性保留
在 Resource.json；选定证书字段已在[批次 15](gofish/READONLY-15.md)改为 Go 默认值，
不再将缺失/null 标量与结构暴露为 Missing/Null。早期差分见[批次 06](gofish/READONLY-06.md)。


`client.get_manager_account(uri)`, `get_role(uri)` and `get_certificate(uri)` now perform
one existing bounded GET and return the corresponding typed view. Certificate strings and
identifier strings use Go zero values; string slices use nil/empty/order/duplicate semantics
and null members become empty strings. Issuer/Subject/selected Status are Value zero structs
when absent/null. Certificate.spdm exposes reported SlotId as an optional signed Int64 on
the fixed 64-bit reference; no SPDM communication or certificate verification is performed.
Full Status/Entity/raw/error APIs remain. After batch 20, the original certificate navigation
case subjects_invalid_later_path still differs; located_duplicates and subjects_empty are repaired.

三个直接类型化 GET 共用既有解析器；证书新增 SPDM 元数据，字符串/列表/结构按 Go 默认值，
原 JSON 保留。完整基础/原字节/错误 API、Status 其余字段及原 subjects_invalid_later_path
路径差异保留；位置重复和空主体观测已修复。

`client.list_referenced_manager_accounts(uri)`, `list_referenced_roles(uri)` and
`list_referenced_certificates(uri)` read direct collection URIs. TypedCollection[T] contains
`items` (Null for Go nil) and `failures` by URI; selected order, duplicates, inline members,
pagination and partial results are supported. AccountService accounts/roles now reuse these
readers through TypedCollection as described in batch 17. Certificates and Boot.Certificates
now use that contract as described in [batch 19](gofish/READONLY-19.md); other owner/navigation
contracts and gaps remain. See [batch 16](gofish/READONLY-16.md) for direct collection scope.

三个直接集合入口复用已有类型，保留顺序/重复/内联、分页和部分成功。批次 17 已将账户
服务 accounts/roles 接通此结果契约；批次 19 接通 owner/Boot 证书集合，其余导航仍有
独立契约与差异；不代表完整一致。

`CollectionError` provides native construction, empty checks and bounded structured error text.
`TypedCollection.collection_error()` returns `None` when there are no failures. The public
`get_collection_objects(path, decode)` and `get_objects(paths, decode)` entry points expose the
existing sequential readers with caller-selected public decoders; query options and GoFish's
concurrent scheduling remain outside their verified contract. `KeyCollection` is now a
compatibility alias of `TypedCollection[Key]`, sharing the same paginator and inline-error text.

CollectionError 提供原生构造、空判断和受限的结构化错误文本；无失败时
TypedCollection.collection_error() 返回 None。两个通用入口复用现有串行读取器，查询选项和
GoFish 并发调度仍未闭合。KeyCollection 现为 TypedCollection[Key] 的兼容别名，共用分页器并
保留 Key 内联错误文字。

`Link::from_json` exposes the same permissive link parser used by collection navigation:
nonempty `@odata.id` wins, otherwise `href`; malformed shapes yield an empty link without
validating it as a request target. `Links` retains nil versus empty arrays, and
`LinksCollection` exposes independent Int64 `odata_count`/`count` fields plus ordered
`to_strings()` conversion. Raw-byte decoding and full error compatibility remain open.

Link::from_json 与集合导航共用宽松解析：非空 @odata.id 优先，其次 href；畸形形状得到空
链接，但不代表可用于请求。Links 保留 nil 与空数组，LinksCollection 提供独立 Int64 计数
和顺序字符串转换；原始字节及完整错误兼容未闭合。

The unreleased certificates(owner) and boot_certificates(system) methods now return
TypedCollection[Certificate], rather than Field[Array[Certificate]]. Read .items and .failures;
Null items represent nil, and successful items can coexist with failures by URI. Missing/null
Boot uses the zero object without a top-level fallback. The owner top-level/server, nested Boot
and VirtualMedia.ClientCertificates sources stay separate. See the [bilingual migration and
52-case evidence](gofish/READONLY-19.md). All six repository call sites are migrated.

未发布的 certificates/boot_certificates 改为 TypedCollection[Certificate]，调用方读取
.items 并检查 .failures；部分成功不能当作全部成功。缺失/null Boot 为零对象，来源不混用。
六处仓内旧调用已迁移；位置/主体数组后续迁移见下，客户端证书仍为独立契约。

The unreleased certificate_location_certificates(locations) and certificate_subjects(owner)
also return TypedCollection[Certificate] after [batch 20](gofish/READONLY-20.md).
Read .items and .failures; missing/null/empty arrays yield Null. Every URI occurrence is
fetched, even when link objects contain Id/inline fields; successful results retain order
and duplicates alongside failures by URI. Returned Subjects are not recursively fetched.
All four old repository calls migrate. Other link-array APIs retain their own contracts.
Full typed decoding, empty-URI/nil-pointer handling, errors, scheduling and paths/limits remain gaps.

位置证书/主体数组也返回 TypedCollection，调用方同时检查 .items/.failures；缺失/null/空
均为 Null。每个 URI 出现一次就 GET 一次，链接内联字段不替代读取，成功项保留顺序、
重复及逐 URI 失败，不递归 Subjects。四处旧调用已迁移，完整 API、空 URI 和路径等仍有缺口。

The existing account_service(root), certificate_service(root) and certificate_locations(service)
now follow the [service singleton lifecycle](gofish/READONLY-18.md): Id-bearing inline content
is consumed once, later calls use the URI, and missing/null/empty results yield Null for Go nil.
Signatures remain Field[Resource]. Read owner.json when original link presence matters; copies
share private consumption state, while fresh GET/parse_resource creates independent state.
The three normal singleton paths do not imply complete typed service/resolver/raw/error APIs.

三个服务单链接签名不变，首次使用 Id 内联，后续按 URI GET，无链接为 Null／Go nil；
原始存在性看 owner.json，副本共享私有消费状态，重新 GET/解析独立。完整服务/基础 API 仍有缺口。

`resolve_link(json)` and `Client::resolve_or_get(link, decode)` expose the same singleton
lifecycle for other native callers. `ResolvedLink.uri()` selects a string `@odata.id` even when
empty, then `href`; malformed shapes become empty links. Copies share inline consumption, fresh
parses are independent, and owner fields use independent state keys. Resolution preserves the
existing response-byte and operation-time budgets. Query options and complete GoFish
error/scheduler behavior remain outside the verified contract.

resolve_link 与 resolve_or_get 已公开同一单链接生命周期。副本共享内联消费，新解析和各
owner 字段保持独立；URI 选择、空链接和读取预算与既有三个服务入口一致。查询选项和完整
GoFish 错误/调度仍未闭合。

### Certificate acceptance checklist / 证书验收清单

The current public Certificate read surface has an explicit regression checklist; it does not
turn selected-field evidence into complete-family equivalence.

| Surface | Current contract and regression coverage |
| --- | --- |
| `Resource::certificate`, `get_certificate` | All nine selected strings, two string lists, both twelve-field identifiers, three Health strings and SPDM SlotId: populated/missing/null/empty/wrong-type cases, null list members, exact signed 64-bit endpoints and lexical/range rejection |
| `certificate_service`, `certificate_locations` | Nil links, consume-once inline data, decorated and later GETs, request sequences, aggregate response-byte and operation-deadline limits |
| Direct, owner and Boot certificate collections | Empty/missing/null members, inline data, ordered duplicates, pagination, partial items and per-URI failures, pagination cycles, page/member/byte/time limits, malformed JSON and unsafe initial URIs |
| Location and subject link arrays | Link source selection, href fallback, duplicate GETs/results, partial failures, nil arrays and retained non-Redfish path differences |

上述清单覆盖当前公开的选定只读 API：全部证书字符串、列表、身份字段、Health 和 SPDM
边界，以及服务单链接、owner/Boot 集合和位置/主体数组的值、错误与请求行为。服务单链接
累计正文与操作期限、typed collection 的分页/成员/字节/时间限制均有 native 回归。

Full Entity/Status and service/location models, unselected fields and enum constants, actions,
write/serialization APIs, exact error representations, paths outside `/redfish/v1` and GoFish's
concurrent scheduling remain open. These checks therefore do not change P/U rows to V or claim
physical-device interoperability.

完整 Entity/Status、服务/位置模型、未选字段与枚举、动作、写入/序列化、完整错误表示、
越界路径及 GoFish 并发调度仍未闭合。上述证据不把 P/U 提升为 V，也不代表实机兼容。

### Certificate metadata and enum constants / 证书元数据与枚举常量

`Certificate` also exposes `odata_context`, `odata_type` and `oem`. `Resource::raw_data()`
returns the exact HTTP response bytes for independently fetched resources; caller-created and
inline resources return an empty byte sequence because no independent response exists.
`CertificateType` has PEM/PEMchain/PKCS7/PKCS12 constants, `CertificateUsageType` has all
11 usage constants, and `KeyUsage` has all 15 constants. Password and all write actions remain
unmapped; CertificateService and CertificateLocations are separate follow-up work.

Certificate 同时提供 OData context、type 和 OEM。Resource::raw_data() 为独立请求保留原始
响应字节，调用方构造及内联资源返回空序列。4 种格式、11 种用途和 15 种 KeyUsage 常量已覆盖。
Password 和所有写动作保持未映射；CertificateService 与 CertificateLocations 后续单独验收。

## Virtual media (Unreleased) / 虚拟介质（未发布）

`client.get_virtual_media(uri)` performs one bounded GET and returns the existing typed view;
`resource.virtual_media()` parses an already fetched resource without another request.
Both use [Go scalar/pointer/slice defaults](gofish/READONLY-21.md) for selected reported
connection/image/media/transfer fields,
Inserted, WriteProtected, VerifyCertificate and Status. `client.virtual_media(owner)` reads
an explicit ComputerSystem or Manager VirtualMedia collection. `client.certificates(media)`
and `virtual_media_client_certificates(media)` read server and client certificate collections
separately. Image is data: the client neither downloads it nor uses its UserName/Password.
VerifyCertificate is the reported service setting, not this client's TLS configuration.

`resource.virtual_media()` also exposes OData/OEM and all five enum types with 24 constants.
`media.certificates(client)` and `media.client_certificates(client)` provide the same bounded
collections through typed VirtualMedia methods, without downloading the image or invoking an
action. Entity and independently fetched raw bytes remain available through `media.resource`.
Password and InsertMedia parameters remain unmapped. See [batch 38](gofish/READONLY-38.md).

`supports_media_insert` and `supports_media_eject` are derived Bool values: true means the
respective advertised action target is a nonempty string, matching the pinned GoFish decoder.
It does not validate the target, grant permission or guarantee that a call would succeed.
ActionInfo-only objects do not set these flags. No control or ActionInfo convenience API is added.

虚拟介质视图保留连接、映像、介质类型、传输和挂载/写保护/证书校验报告值；系统与管理器
集合显式读取，服务器与客户端证书集合分开。Image、UserName 仅是数据，VerifyCertificate
不改变本客户端 TLS。视图同时提供 OData/OEM、五个枚举类型和 24 个常量；media.certificates
与 client_certificates 提供类型化导航，Entity 和独立响应原始字节由 resource 保留。Password
和 InsertMedia 参数未映射，详见[批次 38](gofish/READONLY-38.md)。
两个派生 Bool 只说明对应动作 target 非空，不代表权限或可执行性。
不会因动作声明自动请求 ActionInfo、访问映像、挂载或弹出。新增 get_virtual_media，字段
类型不变但按 Go 零值/可空布尔/列表契约迁移；原始缺失/null 看 resource.json。字符串/
VerifyCertificate 缺失或 null 为 ""/false，Inserted/WriteProtected 为 Null，MediaTypes
为 nil，空数组和顺序重复保留，null 成员为 ""，选定 Status 为零结构。迁移与当前证据见
[批次 21](gofish/READONLY-21.md)，历史差分见[批次 07](gofish/READONLY-07.md)。

Selected VirtualMedia strings and VerifyCertificate now expose Go zero values when absent/
null. Inserted/WriteProtected use Null for nil pointers, preserving explicit false. MediaTypes
uses Null for nil, preserves empty/order/duplicates and converts null members to "". Selected
Status is a Value zero struct when absent/null. The public Field types remain; use resource.json
for original presence. Full Status/Entity/raw/error/unselected-field contracts remain gaps.

`client.list_referenced_virtual_media(uri)` now reads a supplied collection directly.
The unreleased `virtual_media(owner)` and `virtual_media_client_certificates(media)` now
return TypedCollection[VirtualMedia/Certificate], replacing Field[Array[T]]. Read both
.items and .failures: nil links/empty results use Null, ordered duplicates and inline
members survive, and member/later-page failures retain successful items. Top-level
VirtualMedia, ClientCertificates and server Certificates remain separate sources.
Both old in-repo callers migrate; current contracts and evidence are in [batch 22](gofish/READONLY-22.md).

新增 list_referenced_virtual_media 直接集合入口；两个未发布拥有者方法改为 TypedCollection，
调用方读取 .items/.failures，不再直接匹配 Field。nil、重复/内联、页顺序和部分成功保留，
成员按失败 URI、页按初始集合 URI 记录。三个来源不混用，仓内两处旧调用已迁移；详见批次 22。

## Action metadata (Unreleased) / 动作元数据（未发布）

`resource.action_info()` reads Parameters with ten selected string/array/bool fields per
parameter. `info.param_values(name, data_type)` returns the first matching parameter's
AllowableValues without merging duplicates, falling back to later entries or applying defaults.
Missing/null names decode to empty and missing/null/empty DataType is a wildcard, matching
the pinned GoFish search. Parameter scalars use Go zero defaults; missing/null Parameters
and string slices map to Null (nil), empty arrays stay Value([]), null string elements become
empty strings, and null parameter members decode as zero structs. Raw parameter JSON remains
available, including a null element. The returned AllowableValues retains Field with nil as Null;
no matching parameter raises ParameterNotFound. ArraySizeMaximum/Minimum now use exact
Int64 values with integer wire spelling, for the fixed 64-bit Go reference. MaximumValue/
MinimumValue use Double. Missing/null numeric pointers map to Null (Go nil).

`client.action_info(owner, "#ComputerSystem.Reset")` reads exactly the named Actions entry's
`@Redfish.ActionInfo` string under existing path/time/byte limits. It never follows `target`
or selects a different action. Missing/null/empty annotations raise ActionInfoNotSupported,
without a metadata GET; a valid annotation-only object does not require target. The Field
return type remains, with successful reads yielding Value(ActionInfo). System/Manager reset
and VirtualMedia insert metadata reads are compared. No EjectMediaActionInfo convenience
mapping or defect exception is declared.

ActionInfo 保留十个非数值参数属性与原 JSON；标量按 Go 零值，缺失/null 参数与字符串列表
按 nil，空数组保留，字符串 null 成员转为空字符串，null 参数成员转为零值结构。
首次匹配查询不合并、不回退，返回该项 AllowableValues（nil 为 Null）；缺失/null 名称
按空字符串，缺失/null/空 DataType 按通配处理；未匹配报 ParameterNotFound。大小边界用精确
Int64（固定 64 位 Go 参照），数值上下限用 Double，缺失/null 指针均为 Null（Go nil）。
显式注解缺失/null/空字符串抛 ActionInfoNotSupported，不请求元数据；有效注解无需 target，
成功仍为 Value(ActionInfo)。不替换动作、不调用控制。详情与差异见
[原批次 08](gofish/READONLY-08.md)与[默认值/Double 修复证据](gofish/READONLY-11.md)，
以及[不支持元数据的发现行为](gofish/READONLY-12.md)；
弹出链接疑点见[参考核验](gofish/ACTION-INFO-ROUTING-01.md)。


## Eager connection (Unreleased) / eager 连接（未发布）

`ClientConfig::new(endpoint)` builds native connection settings. `connect(config)` reads and
caches ServiceRoot once, then imports a validated `ClientSession` or creates a session with the
advertised collection. `get_service()` returns the cached root for eager clients and `None` for
lazy `Client::new`. `connect_default`, `connect_context` and `connect_default_context` provide
anonymous and native-cancellation entry points. AutoExpand selects `.`, `~` or `*` from service
capabilities and clamps levels to `MaxLevels`. BasicAuth is rejected before any request;
Insecure, arbitrary HTTP transports, dump writers, pooling and CloneWithSession remain unmapped.

ClientConfig::new 创建原生连接配置。connect 只读取一次 ServiceRoot，再导入或创建会话，
避免重复发现；get_service 返回缓存根。支持匿名和原生取消入口。AutoExpand 按服务能力选择
展开符并限制 MaxLevels。BasicAuth 在请求前拒绝；Insecure、任意 HTTP transport、DumpWriter、
连接池和 CloneWithSession 保持未映射。

## Certificate service and enrollment reads (Unreleased) / 证书服务与登记读取（未发布）

`resource.certificate_service()`, `resource.certificate_locations()` and
`resource.certificate_enrollment()` decode reported metadata while retaining the original
`Resource` and its independently fetched raw bytes. Direct `get_*` and
`list_referenced_certificate_*` entry points use the existing bounded readers. The service's
`certificate_locations(client)`, `certificate_enrollments(client)` and
`enrollment_ca_certificates(client)` return typed `Field` values with consume-once inline
handling. The last two preserve GoFish's single-resource return types despite their plural
property names. `locations.certificates(client)` and enrollment certificate methods reuse
existing ordered collection or direct GET behavior; no enrollment server is contacted.

CertificateEnrollment exposes non-secret top-level state, enrollment status and all 11
challenge/protocol/operation constants. Its `acme` view reads ChallengeType, EABKeyID and Email;
`csr_parameters` reads 17 non-secret identity, algorithm, array and key-size fields. KeyBitLength
uses nullable Int64 with exact 64-bit parsing. EABKeyID is an identifier, not key material.
EABKey, ChallengePassword, SCEP configuration, GenerateCSR, replacement, update and all
enrollment operations remain unmapped. Existing `client.certificate_service(root)` and
`client.certificate_locations(resource)` generic navigation signatures are unchanged; decode
their returned Resource for the typed views. See [batch 28](gofish/READONLY-28.md) and
[batch 29 contracts and evidence](gofish/READONLY-29.md).

resource.certificate_service()、certificate_locations() 和 certificate_enrollment()
提供保留原 Resource 及独立响应字节的元数据视图，直接 GET 与集合读取复用既有限额。
三条服务链接返回带 consume-once 内联语义的类型化 Field；后两者按 GoFish 实际签名返回
单资源，而非按复数名称猜测集合。位置与登记证书导航复用既有集合或单 GET 行为，不访问
登记服务器。CertificateEnrollment 暴露非秘密顶层状态、11 个枚举常量、ACME 三字段及
CSR 十七字段；KeyBitLength 使用精确 Int64，EABKeyID 仅为标识。EABKey、ChallengePassword、
SCEP 配置、GenerateCSR、替换、更新及登记操作仍未映射。旧通用导航签名不变，详见
[批次 28](gofish/READONLY-28.md)与[批次 29](gofish/READONLY-29.md)。

## Settings read models (Unreleased) / Settings 只读模型（未发布）

`Settings::from_json`, `MaintenanceWindow::from_json`,
`OperationApplyTimeSupport::from_json` and `PreferredApplyTime::from_json` decode reported
settings metadata without applying it. Ten apply-time constants are available. SettingsObject
follows GoFish's custom Link extraction and is returned only as metadata; it is never used for
PUT/PATCH. Settings and OperationApplyTimeSupport expose
`maintenance_window_resource(client)`, returning a generic Resource or Null. Empty links do
not issue a GET. Missing Messages now correctly use Null for Go's nil slice.
`SettingsAttributes::from_json` adds String, Float64, Int and Bool helpers for JSON-backed
maps. Formatting follows Go's `%v` exponent rules and UTF-8 map-key ordering. Missing numeric
values return zero; non-numbers raise ExpectedNumber. Int follows the measured host contract:
positive overflow is Int64 min on Linux and max on macOS, while negative overflow is Int64 min.
See [batch 35](gofish/READONLY-35.md) and [batch 34](gofish/READONLY-34.md).

上述 from_json 解码器仅读取设置元数据，不应用设置。十个应用时间常量已提供。
SettingsObject 按 GoFish 自定义 Link 规则提取，仅作元数据，不用于 PUT/PATCH。两类
maintenance_window_resource(client) 返回通用 Resource 或 Null，空链接零请求。Messages
缺失值已按 Go nil slice 修正为 Null。SettingsAttributes::from_json 已补齐 String、
Float64、Int、Bool 辅助方法，支持 Go %v 指数形式、UTF-8 键序、数值转换和 ExpectedNumber
受检错误，详见[批次 34](gofish/READONLY-34.md)与[批次 35](gofish/READONLY-35.md)。

## Session metadata (Unreleased) / 会话元数据（未发布）

`resource.session()` exposes reported identity, origin IP, context, created/expiration times,
OData context/type, OEM fields, session type, roles and username. `get_session(uri)` reads one
resource, and `list_referenced_sessions(uri)` uses the shared typed collection reader with
inline members, order, duplicates and partial failures. All nine `SessionTypes` constants are
available. Password, Token, AuthToken and OutboundConnection remain unmapped; sensitive fields
are not added to the typed view.

resource.session() 提供身份、来源 IP、上下文、创建/到期时间、OData 信息、OEM、会话类型、
角色和用户名。get_session 读取单资源，list_referenced_sessions 使用共享集合读取器并保留
内联、顺序、重复和部分失败。全部九种 SessionTypes 常量已提供；Password、Token、AuthToken
和 OutboundConnection 保持未映射，不在类型化视图中暴露敏感字段。

`resource.session_service()` exposes absolute/inactivity timeouts as exact UInt64 values,
their enable flags, ServiceEnabled, selected Status strings and OData/OEM metadata. Direct
`get_session_service(uri)` and `list_referenced_session_services(uri)` use bounded readers.
`service.sessions(client)` follows only its explicit Sessions link and never constructs a
fallback URI. Password and Token remain outside the typed Session view, and
SessionService.Update remains unmapped. See [batch 33](gofish/READONLY-33.md).

resource.session_service() 以精确 UInt64 提供绝对/闲置超时、启用标志、ServiceEnabled、
选定 Status 字符串和 OData/OEM。直接 GET 与服务集合复用有界读取器；sessions(client)
仅跟随显式 Sessions 链接，不构造回退 URI。Password、Token 仍不进入类型化 Session 视图，
SessionService.Update 未映射，详见[批次 33](gofish/READONLY-33.md)。

## Account and role inventory (Unreleased) / 账户与角色清单（未发布）

`resource.manager_account()` exposes 15 selected identity/state/type fields and
`resource.role()` exposes six role/privilege fields. Both retain their Resource; scalar and
string-slice defaults now follow GoFish as described above. ManagerAccount also exposes
MFABypass.BypassTypes with the same nil/string-slice behavior and validates its object type.
`client.account_service(root)` returns a generic Resource; `accounts(service)` and
`roles(service)` read their explicit collections and now return TypedCollection with .items
and .failures, replacing Field arrays in the unreleased API. Missing/null/empty results use
Null for Go nil; order/duplicates and partial results are retained. See the
[migration and remaining differences](gofish/READONLY-17.md). `account_role(account)` follows Links.Role,
without constructing a URI from RoleId or following AlternateRoleId. `certificates(account)`
reuses the existing reader for advertised identity certificates.

RoleId, resource Id, linked role, enabled/locked state, expiration strings and privilege
lists are independent reports. The library does not decide effective permissions, disable
expired accounts, unlock users, create credentials or operate MFA. SecretKeySet is a reported
boolean, not a retrieved secret. Contact/identity data and unselected raw properties may be
private; the offline example outputs only synthetic counts/presence, and no live inventory
traversal is added. See [scope and evidence](gofish/READONLY-09.md).

账户读取 15 个身份/状态/类型字段及 MFABypass，角色读取 6 个编号/权限字段；保留原资源，
标量/字符串列表按 GoFish 默认值处理，MFABypass 同时校验对象类型，不配置或绕过 MFA。
服务返回通用 Resource；accounts/roles 集合返回 TypedCollection，迁移后同时检查 items
与 failures，保留 nil、顺序/重复和部分结果。Links.Role 显式读取，不由 RoleId 猜路径。
状态、到期时间和权限列表各自保留，不推导有效权限或修改账户/MFA。SecretKeySet 仅是
报告布尔值，不是获取密钥。身份和联系信息可含私密数据；离线示例仅输出合成数量/存在性，
本批未增加实机示例的账户扫描。

`ManagerAccount.snmp` now provides SNMPUserInfo's six fields: authentication/encryption
key strings, key-set flags and protocol strings. Missing/null nested objects use a zero
struct; scalar nulls use Go defaults; unknown protocols remain strings. Selected malformed
fields now fail decoding. These are reported settings, independent of AccountTypes;
no SNMP configuration or key use occurs. The comparison uses absent/null keys only.
`account_role(account)` keeps Field[Role], returning Null for missing/null/empty Links.Role;
nonempty @odata.id wins over href, inline data does not replace GET. Inspect account.json
for original link presence. Existing caller/fixture nil projections migrate. See
[the contract and limited evidence](gofish/READONLY-23.md).

ManagerAccount 新增 SNMP 六字段视图，缺失/null 为零结构，标量按 Go 默认值，未知协议保留。
新选定错误类型参与校验；不依赖 AccountTypes 推导，不配置 SNMP 或使用密钥，夹具密钥均
缺失/null。account_role 签名保持，空 Links.Role 返回 Null，URI 按 Link 选择，有 URI
仍 GET；原始存在性查 account.json，旧调用/夹具 nil 投影已迁移，详见批次 23。

## AccountService policy view (Unreleased) / 账户服务策略视图（未发布）

`resource.account_service()` decodes 25 selected field rows, including four provider
core views and one MFA view. Policy fields include authentication capability strings, enable/change-action flags, password guidance, four restriction/supported-type
lists and three Status strings via Health. `client.get_account_service(uri)` uses the
existing total-byte and operation-time wrapper. Pass view.resource to existing accounts/roles
readers; account_service(root) remains Field[Resource]. Raw JSON preserves presence. The
actual Go HTTPBasicAuth absent/null default remains empty, with no authentication-policy
inference. Nine additional numeric/reset fields use UInt64, nullable UInt64/Int64 and bool,
with exact wire integer decoding and Go scalar/pointer defaults. Sampled 64-bit boundaries
are measured. Full provider configuration, Status, Entity and raw APIs remain open. See [batch 24](gofish/READONLY-24.md) and
[numeric batch 25 and its limits](gofish/READONLY-25.md).

新增账户服务选定视图和受总字节预算/操作期限保护的直接 GET，通过 .resource 复用既有
账户/角色集合；旧导航签名不变。参考实际缺失/null BasicAuth 为空字符串，不推导 Enabled
或权限，不应用设置。批次 25 补九项数值/复位读取，UInt64/Int64 精确保留选定整数边界；
完整模型、外部提供者、Status/原字节等仍有缺口。

## External account providers (Unreleased) / 外部账户提供者（未发布）

`Resource::external_account_provider` exposes AccountProviderType, Priority, Retries,
ServiceAddresses, ServiceEnabled and TimeoutSeconds; `get_external_account_provider`
uses the existing total-byte and operation deadline wrapper. AccountService adds
active_directory/ldap/oauth2/tacacsplus zero-struct views without extra GETs. Direct
`list_referenced_external_account_providers` and owner
`additional_external_account_providers(service.resource)` return TypedCollection: read
.items and .failures for nil/order/duplicate/inline/paged/partial results. Existing
`certificates(provider.resource)` follows the provider's advertised certificate collection.
Old signatures remain unchanged. Full Authentication/protocol/role mapping/Entity/raw/error
APIs remain gaps; addresses are reported without being contacted. See
[batch 26 contracts and evidence](gofish/READONLY-26.md).

提供者核心六字段、四个内置零值视图及额外集合形成正常只读链，GET/集合保留原预算、期限
和路径边界。显式 0/空列表与 nil 区分；不读取真实凭据或应用配置，完整模型等待办保留。
旧签名不变，证书导航复用 .resource，具体默认值与部分结果见批次 26。

## AccountService MFA reads (Unreleased) / 账户服务 MFA 读取（未发布）

`service.multi_factor_auth` reads six reported settings objects. The client certificate
and SecurID views use `certificates(client)` to follow their individual Certificates links.
The typed collection returns `.items` and `.failures` under existing request limits.
[Batch 27 read contract and evidence](gofish/READONLY-27.md).

六个 MFA 只读设置视图通过 `service.multi_factor_auth` 获取。客户端证书与 SecurID
各从自身 Certificates 链接读取集合，返回已有部分结果结构。默认值、公开属性及
对照范围见[批次 27](gofish/READONLY-27.md)。

## Key resources (Unreleased) / Key 资源（未发布）

`client.get_key(uri)` fetches a single advertised URI using the existing GET limits and
returns `Key`. `resource.key()` parses an already fetched resource without another request.
Key exposes KeyString, KeyType, UserDescription, `nvmeof : KeyNVMeoF`, `ssh : SSHKey`,
OData context/type and OEM. Independently fetched raw bytes remain in `key.resource.raw_data()`.
Five enum aliases cover KeyType, SSH algorithms, ECDSA curves, NVMe-oF hashes and security
protocols, with all 24 pinned constants. See [batch 30 metadata and evidence](gofish/READONLY-30.md).

`resource.key_policy()` decodes the complete KeyPolicy read model. `get_key_policy(uri)` uses
the bounded direct reader, and `list_referenced_key_policys(uri)` preserves the pinned GoFish
spelling while using the shared typed collection reader. Six NVMe-oF allow lists use their
declared enum aliases, and all ten remaining constants are available. IsDefault is reported
without applying it; KeyPolicy.Update remains unmapped. See [batch 31](gofish/READONLY-31.md).

`resource.key_service()` exposes KeyService OData/OEM metadata. Direct
`get_key_service(uri)` and `list_referenced_key_services(uri)` reuse the bounded readers.
`service.nvmeof_key_policies(client)` and `service.nvmeof_secrets(client)` follow their own
advertised collections with nil links returning no items and no GET. Secret navigation uses
the existing Key model without interpreting or using KeyString. See [batch 32](gofish/READONLY-32.md).

NVMe-oF exposes HostKeyId, NQN, OEMSecurityProtocolType, SecureHashAllowList and
SecurityProtocolType; SSH exposes Comment, Fingerprint and RemoteServerHostName.

```mbt nocheck
let key = client.get_key(key_uri)
let reported_type = key.key_type.value()
let reported_fingerprint = key.ssh.fingerprint.value()
```

Scalars use Go empty-string defaults; missing/null nested objects decode to zero structs,
independently of KeyType. SecureHashAllowList uses Null for nil, preserves empty arrays,
order and duplicates, and maps null members to empty strings. Unknown strings are retained.
Resource.json keeps original parsed presence and OEM data. KeyString is returned unchanged
and may contain sensitive material; it is never interpreted, installed or used to authenticate.
Reported host names, host-key IDs and action links are data and are not followed.

新增单资源类型化 GET 与已有 Resource 解析，覆盖 Key、NVMe-oF 和 SSH 的业务属性。
同时提供 OData/OEM、独立响应原始字节、五个枚举别名及全部 24 个固定常量，详见
[批次 30](gofish/READONLY-30.md)。
resource.key_policy() 提供完整 KeyPolicy 只读模型；get_key_policy 使用有界 GET，
list_referenced_key_policys 保留 GoFish 拼写并复用共享集合读取器。六类 NVMe-oF 允许列表
使用声明枚举，十个剩余常量已补齐。IsDefault 仅作报告，不应用策略，KeyPolicy.Update
仍未映射，详见[批次 31](gofish/READONLY-31.md)。
resource.key_service() 提供 KeyService OData/OEM，直接 GET 和服务集合复用有界读取器。
nvmeof_key_policies 与 nvmeof_secrets 分别读取显式集合，空链接无项目且不发起 GET；
秘密导航复用 Key 模型但不解释或使用 KeyString，详见[批次 32](gofish/READONLY-32.md)。
标量/嵌套结构/字符串列表按 Go 默认值；未知字符串、列表顺序和重复保留，不根据 KeyType
跳过另一嵌套结构。原 JSON 保留 null/OEM。KeyString 可能含敏感材料，由调用方管理，
本库不解析、安装、使用或自动输出，不跟随报告中的主机或动作链接。

ManagerAccount.Keys and ListReferencedKeys now have a selected collection path, described in
[batch 14](gofish/READONLY-14.md). KeyCollection exposes successful items and per-URI failures
together; when there are no successful items, items is Null (Go nil). The reader retains order/duplicates, uses
inline Id-bearing records and follows continuation pages, preserving partial results.
The existing Key parser is reused. Full Entity/raw/error APIs, broader paths/limits and
GoFish's concurrent scheduling remain gaps. See also [single-Key scope](gofish/READONLY-13.md).

账户 Keys 与批量读取新增选定调用链，结果须同时检查 items 与 failures；无成功项目为 Null。
保留顺序/重复、使用内联 Id 成员并跟随分页，失败时仍返回成功项目。复用 Key 解析器，
完整基础/原字节/错误 API、路径/限额与并发调度差异保留，不表示 Key 资源族完整一致。
