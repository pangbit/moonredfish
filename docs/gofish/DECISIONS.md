# Alignment contract and remaining gaps / 对齐契约与剩余差距

MoonRedfish targets the selected read-only behavior of GoFish v0.27.0
(`4cc897fb5c172996e8f34a31a5d1012b45a287a7`). The [two-DMTF exception rule](EXCEPTIONS.md)
requires a reproducible GoFish defect and corroborating behavior from both pinned official
implementations before choosing a DMTF reference behavior. The verified exception count is zero.

MoonRedfish 参照固定 GoFish v0.27.0 的选定只读行为。[双 DMTF 例外规则](EXCEPTIONS.md)
要求 GoFish 缺陷可复现，并由两个固定官方实现分别验证替代行为。已核实例外为零。

The [public comparison summary](PUBLIC-EVIDENCE.md) links each batch's results,
technical notes and current synthetic test harness.

[公开验证记录](PUBLIC-EVIDENCE.md)链接各批次结果、技术说明和现行合成对照脚本。

## Approved native mapping / 已批准的原生映射

The 2026-11-18 P0 decision uses MoonBit-native semantic mapping rather than Go source/ABI
compatibility. Apply these rules per item and record the resulting public shape before V.

| Go declaration shape | MoonBit-native translation |
| --- | --- |
| Pointer, nil, scalar and slice presence | Use the field's approved `Option`/`Field`/zero-value mapping; do not impose one presence policy on every resource |
| Slice plus error or other multiple returns | Use a public result value such as `TypedCollection[T]`; preserve successful values and failures explicitly |
| `context.Context`, cancellation and deadlines | Use MoonBit async cancellation, timeout and cancellation-protected cleanup; do not model cancellation as an ordinary catchable error |
| Callbacks, channels and concurrent completion | Use async functions/task groups with explicit ordering and bounded work; do not assume goroutine scheduling or expose unbounded tasks |
| Raw HTTP response/client and interfaces | Use public native facade types with an explicit safety contract; do not expose private helper types or silently reproduce secret-bearing dumps |
| Embedding and promoted members | Use explicit fields/delegation and record declaring/effective symbols; do not pretend MoonBit has Go embedding or ABI layout |

## Approved compatibility safety exceptions / 已批准的兼容安全例外

These exceptions are approved for the native compatibility contract. They are **not** verified
GoFish defects or DMTF exceptions. They do not promote affected rows to V and cannot be used
for a literal zero-difference claim.

| ID | Related behavior | Retained native exception and boundary |
| --- | --- | --- |
| S01 | B02 transport trust | HTTPS with verified system/custom roots is mandatory; only explicit loopback HTTP is allowed, with no Insecure switch or arbitrary custom transport |
| S02 | B03 redirects and connections | Do not follow redirects; close each request connection rather than reproducing Go proxy/HTTP2/pooling behavior |
| S03 | B04 resource use | Keep per-request/operation deadlines and response/page/member/aggregate-byte budgets, even where GoFish is unbounded |
| S04 | B10/B11 session lifecycle | Keep strict 201/token/Location checks, constrained session targets and visible logout errors/retry state; do not silently accept ambiguous authentication outcomes |
| S05 | B12 diagnostics | Keep bounded machine identifiers and minimized errors; do not retain raw response bodies or expose unredacted request/response dumps |
| S06 | Same-host paths | Keep the `/redfish/v1` path allowlist, including rejection of same-host `/outside` paths; this is a native safety exception, not a verified upstream defect |

B05 scheduling, B09 JSON details and B13/B18 query/response/header semantics are not approved
as closed by this register. They remain explicit work items under P1-B/P1-C.

上述例外属于用户批准的原生兼容安全边界，不是已核实的 GoFish/DMTF 缺陷例外。例外本身
不会把条目标为 V，也不能用于宣称零差异。调度、JSON、查询/响应/头语义继续逐项验收。

| Area / 范围 | Current implementation and next work / 当前状态与后续工作 |
| --- | --- |
| Scalar/null/list decoding / 标量、空值、列表 | Account/Role, ActionInfo, Key and selected Certificate/CertificateIdentifier models use Go scalar and nil/string-slice defaults. ActionInfo null parameter members and Key missing/null nested models use zero structs; raw presence remains in JSON. Other families still require migration / 账户角色、动作参数、Key 和选定证书字段已迁移，其余仍有缺口 |
| Nested model validation / 嵌套模型校验 | MFABypass and Certificate.SPDM/SlotId are decoded. SNMPUserInfo's six selected fields now decode with Go defaults; Password, full AccountService and other model-wide validation remain incomplete / SNMP 六字段已选定实现，Password、完整账户服务与其他模型校验仍未完整 |
| Numeric types and spelling / 数值类型与拼写 | ActionInfo size and SPDM slot pointers use exact signed Int64 for the fixed 64-bit Go reference and reject decimal/exponent spellings; numeric limits use Double. Other numeric fields still need property-specific alignment / 动作参数及 SPDM 指针已补，其他数值仍须逐字段处理 |
| Error representation / 错误表示 | ActionInfo lookup uses ParameterNotFound; absent/null/empty metadata annotations use ActionInfoNotSupported. Malformed fields retain InvalidResponse versus Go json type errors; Key, direct typed collections, AccountService Accounts/Roles and selected owner/Boot certificate collections and location/subject arrays retain partial items and per-URI failures; other owner collections and complete errors still differ / Key、直接集合、账户服务、选定 owner/Boot 及位置/主体数组已携带部分结果，其余导航与完整错误仍有差异 |
| Collections and inline data / 集合与内嵌 | Key and direct account/role/certificate collections cover selected nil, inline, duplicates and items-plus-error behavior. AccountService Accounts/Roles and five mapped owner/Boot certificate entries reuse direct readers; location/subject arrays reuse typed GET/error accumulation; three singleton service entries have selected consume-once inline/GET/nil behavior. Other owner navigation, full typed resolver/model and collection gaps remain open. Implement reference order/source/result behavior in the existing contract, without adding a global mode / 在既有契约内继续修复，不新增模式 |
| Paths, authentication and diagnostics / 路径、认证、诊断 | Same-host paths outside /redfish/v1 remain a measured difference. Explicit transport/auth options and safe diagnostic output require their own reviewed implementations; no implicit fallback or credential dump is added / 不用猜测的降级或输出凭据填补缺口 |

## P1-A collection foundation / P1-A 集合基础

`CollectionError` now provides native construction, empty checks and bounded structured text;
`TypedCollection.collection_error()` returns `None` for no failures. Public
`get_collection_objects` and `get_objects` reuse the existing sequential readers, and
`KeyCollection` is a compatibility alias of `TypedCollection[Key]`. The seven mapped rows are
**612 P / 10,968 U / 0 V**. Error text uses bounded categories under S05; query options,
GoFish scheduling and full error compatibility remain open, so this batch adds no V.

已新增原生 CollectionError、通用集合读取及 Key 兼容别名，消除重复分页器。七项映射更新为
612 P / 10,968 U / 0 V。错误文本按 S05 使用受限分类，查询、并发调度和完整错误兼容未闭合，
本批不新增 V。

## P1-B ResolvedLink foundation / P1-B ResolvedLink 基础

`ResolvedLink` now exposes URI selection and consume-once inline resolution through
`resolve_link` and `Client::resolve_or_get`. Copies share consumption state, fresh parses are
independent, and different owner fields retain independent keys. AccountService,
CertificateService and CertificateLocations use the same public helper with existing
aggregate-byte and operation-time limits. Five additional mappings produce
**617 P / 10,963 U / 0 V**. Raw-byte decoding, query options and complete GoFish error/scheduler
behavior remain open.

ResolvedLink 已公开 URI 选择和 consume-once 内联解析，副本共享消费状态，新解析及各 owner
字段保持独立。三个服务单链接复用公共助手并保留累计字节和操作期限。新增五项映射为
617 P / 10,963 U / 0 V；原始字节、查询选项和完整错误/调度仍未闭合。

## P1-B JSON links / P1-B JSON 链接

`Link`, `Links` and `LinksCollection` now expose the reference's permissive link parsing,
ordered string conversion and independent Int64 count fields. `Links` uses
`Field[Array[Link]]` to retain nil versus empty, and the existing `collection_link` helper
reuses the same public parser. Ten additional mappings produce **627 P / 10,953 U / 0 V**.
Raw-byte decoding and full error behavior remain open; no V is claimed.

Link、Links 和 LinksCollection 已覆盖宽松链接解析、顺序字符串转换及独立 Int64 计数；
Links 保留 nil 与空数组，现有 collection_link 复用公共解析器。新增十项映射为
627 P / 10,953 U / 0 V；原始字节和完整错误行为未闭合，不新增 V。

## P1-B Entity ETag metadata / P1-B Entity ETag 元数据

`Resource` now captures JSON or HTTP ETags, sanitizes `-gzip`, and exposes
`get_etag`/`set_etag`, quote stripping, match disabling and conditional `If-Match` headers.
HTTP headers are used only when JSON has no ETag, and header generation updates stored state
without changing parsed JSON. Nine additional mappings produce **636 P / 10,944 U / 0 V**.
Reload/Refresh, raw 304 responses, conditional GETs and all mutations remain open.

Resource 已支持 JSON/HTTP ETag 捕获、gzip 后缀清理、读取/设置、去引号、禁用匹配及
If-Match 条件头；JSON 优先，原始 JSON 不被修改。新增九项映射为 636 P / 10,944 U / 0 V。
Reload/Refresh、原始 304、条件 GET 和写操作仍未实现。

## P1-C conditional reads / P1-C 条件读取

`ReloadResult` preserves the original resource and error together. `Resource::refresh` sends
`If-None-Match` when an ETag exists and otherwise reloads unconditionally; `Resource::reload`
accepts explicit headers. HTTP 304 raises `NotModified` on generic GET and returns the original
resource in ReloadResult, while successful reads return a fresh resource and nil error.
`is_412_precondition_failed` recognizes only HTTP 412. Four additional mappings produce
**640 P / 10,940 U / 0 V**. Query options and raw response APIs remain open.

ReloadResult 同时保留原资源和错误；refresh 在有 ETag 时发送 If-None-Match，否则无条件
重新读取，reload 支持自定义请求头。通用 GET 对 304 返回 NotModified，条件读取保留原对象；
412 判断仅识别对应 HTTP 状态。新增四项映射为 640 P / 10,940 U / 0 V。查询选项和原始
响应 API 未闭合。

## P1-C query options / P1-C 查询选项

`APIFilter` supports ordered skip/top and reset/clear. `QueryGroup` separates collection and
resource expansion, with client defaults before caller options. `get_collection_objects`
applies caller options to the first page, retries failed expanded reads without expand when
enabled, and drops caller options for continuation pages while retaining client defaults.
The pinned baseline's additional `?` on an existing query is preserved, not silently replaced
with the later upstream fix. ClientSettings exposes default query options. Twenty-eight
additional mappings produce **668 P / 10,912 U / 0 V**. Raw response APIs remain open.

APIFilter 支持有序 skip/top 和重置；QueryGroup 分离 collection/resource 展开选项，先应用
客户端默认值。集合读取首页展开、失败时按需回退，continuation 丢弃调用方选项但保留客户端
默认值；既有查询串后再追加 ? 的基线行为保持，不套用后续上游修复。新增 28 项映射为
668 P / 10,912 U / 0 V。原始响应 API 未闭合。

## P1-C raw responses / P1-C 原始响应

`HttpResponse` exposes bounded status, headers and body without JSON decoding, and `HttpResult`
preserves 304 as response plus NotModified. `Client::get_response` accepts caller headers,
uses ServiceRoot for an empty path, and accepts only 200/201/202/204 as ordinary success.
Other statuses return the minimized HTTP error without a raw result. Generic resource GET uses
the same status rules. Three additional mappings produce **671 P / 10,909 U / 0 V**.
Arbitrary methods, raw write bodies and multipart remain outside the read-only scope.

HttpResponse 提供有界状态、响应头和正文，HttpResult 保留 304 响应与 NotModified。
get_response 支持自定义请求头和空路径默认根，普通成功仅接受 200/201/202/204；其他状态
返回受限 HTTP 错误且无原始结果。资源 GET 使用同一规则。新增三项映射为
671 P / 10,909 U / 0 V。任意方法、写请求正文和 multipart 仍超出只读范围。

## P1-D session metadata / P1-D 会话元数据

`Session` exposes reported identity, origin, timestamps, type, role and OEM metadata through
`get_session` and `list_referenced_sessions`, using the shared typed collection reader and all
nine SessionTypes constants. Twenty-six additional mappings produce
**697 P / 10,883 U / 0 V**. Password, Token, AuthToken and OutboundConnection remain unmapped;
sensitive fields are not added to the typed view merely to increase coverage.

Session 已支持身份、来源、时间、类型、角色和 OEM 元数据的单资源及集合读取，并覆盖全部
SessionTypes 常量。新增 26 项映射为 697 P / 10,883 U / 0 V。Password、Token、AuthToken 和
OutboundConnection 保持未映射，不为增加覆盖率暴露敏感字段。

## P1-D eager connect / P1-D eager 连接

`ClientConfig` supports endpoint, credentials, imported ClientSession and AutoExpand while
preserving native transport limits. `connect` caches ServiceRoot once, creates or imports a
session without duplicate discovery, and computes expansion from service capabilities and
MaxLevels. `connect_context`/`connect_default_context` use native async cancellation.
Ten additional mappings produce **707 P / 10,873 U / 0 V**. BasicAuth is rejected before I/O;
Insecure, arbitrary HTTPClient, DumpWriter, pooling/TLS tuning and CloneWithSession remain U.

ClientConfig 支持端点、凭据、导入会话和 AutoExpand。connect 缓存一次 ServiceRoot 并避免
重复发现，按服务能力和 MaxLevels 配置展开；context 入口使用原生异步取消。新增 10 项映射为
707 P / 10,873 U / 0 V。BasicAuth 在 I/O 前拒绝；Insecure、任意 HTTPClient、DumpWriter、
连接池/TLS 调优和 CloneWithSession 保持未映射。

## P2 Certificate metadata / P2 证书元数据

`Certificate` now includes OData context/type and OEM alongside the existing identifiers and
SPDM data. `Resource::raw_data()` preserves exact HTTP response bytes for independently fetched
resources, while caller-created and inline resources return an empty byte sequence. Four
CertificateType, eleven CertificateUsageType and fifteen KeyUsage constants complete the domain
metadata. Thirty-eight additional mappings produce **745 P / 10,835 U / 0 V**. Password,
ForceAutomaticRenew, Rekey, Renew and Update remain unmapped; CertificateService/Locations are
handled separately.

Certificate 已补齐 OData context/type 和 OEM。Resource::raw_data() 为独立请求保留原始响应
字节，调用方构造及内联资源返回空序列。4 种证书格式、11 种用途和 15 种 KeyUsage 常量已覆盖。
新增 38 项映射为 745 P / 10,835 U / 0 V。Password、自动续期、Rekey、Renew、Update 保持
未映射；CertificateService/Locations 在下一记录中验收。

## P2 Certificate service reads / P2 证书服务读取

`CertificateService`, `CertificateLocations` and non-secret `CertificateEnrollment` now have
typed metadata, bounded direct GETs and shared collection readers. Three service links use
`ResolvedLink` with consume-once inline behavior. `CertificateEnrollments` and
`EnrollmentCACertificates` retain the pinned single-resource return types. Enrollment Link
arrays/direct links and CertificateLocations arrays retain ordered GETs and partial results.
Eleven enum constants and nullable UInt64 renewal days are included. Sixty additional mappings
produce **805 P / 10,775 U / 0 V**. At that batch boundary, ACME/CSR/SCEP configuration,
secret values, Update, GenerateCSR, ReplaceCertificate and all other mutations remained U;
non-secret ACME/CSR fields continue in the next record.

CertificateService、CertificateLocations 和非秘密 CertificateEnrollment 已提供类型化元数据、
有界 GET 和共享集合读取。三条服务链接保持 ResolvedLink 的 consume-once 内联语义；
CertificateEnrollments 与 EnrollmentCACertificates 按固定签名返回单资源。登记链接和位置
证书数组保留顺序及部分失败。新增 11 个枚举常量和可空 UInt64 续期天数，60 项新映射为
805 P / 10,775 U / 0 V。批次边界时 ACME/CSR/SCEP 配置、秘密值及所有写操作仍为 U；
非秘密 ACME/CSR 字段由下一记录继续处理。

## P2 ACME and CSR metadata / P2 ACME 与 CSR 元数据

`CertificateEnrollment.acme` now exposes ChallengeType, EABKeyID and Email without EABKey.
`CertificateEnrollment.csr_parameters` exposes all 17 non-secret CSR fields, including
nullable Int64 KeyBitLength, AlternativeNames and KeyUsage. Missing/null nested objects use
zero structs; empty arrays, null string members, unknown values and exact signed 64-bit
endpoints retain the selected reference behavior. Twenty-four additional mappings produce
**829 P / 10,751 U / 0 V**. EABKey, ChallengePassword, SCEP configuration and every mutation
remain U.

CertificateEnrollment.acme 提供 ChallengeType、EABKeyID 和 Email，不包含 EABKey；
csr_parameters 提供全部 17 项非秘密 CSR 字段，包括可空 Int64 KeyBitLength、AlternativeNames
和 KeyUsage。缺失/null 嵌套对象使用零值，空数组、null 字符串成员、未知值和精确 64 位端点
按选定参考行为保留。新增 24 项映射为 829 P / 10,751 U / 0 V。EABKey、ChallengePassword、
SCEP 配置及所有写操作仍为 U。

## P2 Key metadata and enum domain / P2 Key 元数据与枚举域

`Key` now includes OData context/type and OEM alongside its existing domain fields, with
Entity and RawData available through `Key.resource`. KeyType, SSHAlgoKeyType, ECDSACurveType,
NVMeoFSecureHashType and NVMeoFSecurityProtocolType are string aliases with all 24 pinned
constants. The NVMe-oF hash list and protocol field use their declared aliases. Thirty-four
additional mappings produce **863 P / 10,717 U / 0 V**. Key.Update, key interpretation,
installation and authentication use remain unmapped.

Key 已补全 OData context/type 和 OEM，并通过 resource 提供 Entity 与原始字节。五个字符串
枚举别名及全部 24 个固定常量已覆盖，NVMe-oF 哈希列表和协议字段使用声明类型。新增 34 项
映射为 863 P / 10,717 U / 0 V。Key.Update、密钥解释、安装及认证使用仍未映射。

## P2 KeyPolicy read model / P2 KeyPolicy 只读模型

`KeyPolicy` now exposes IsDefault, KeyPolicyType, six typed NVMe-oF allow lists and OData/OEM
metadata, with Entity/RawData through Resource. `get_key_policy` and
`list_referenced_key_policys` use the bounded direct and shared collection readers; the latter
preserves the pinned GoFish spelling. All ten remaining enum constants are included.
Thirty-three additional mappings produce **896 P / 10,684 U / 0 V**. KeyPolicy.Update is the
only unmapped declaration left in this file and remains outside read-only scope.

KeyPolicy 已提供 IsDefault、KeyPolicyType、六类类型化 NVMe-oF 允许列表和 OData/OEM，
Entity/RawData 由 Resource 保留。直接 GET 与 ListReferencedKeyPolicys 分别复用有界读取器和
共享集合读取器，并保留固定 GoFish 拼写。全部十个剩余常量已覆盖，新增 33 项映射为
896 P / 10,684 U / 0 V。KeyPolicy.Update 是该文件唯一仍未映射的声明，继续排除在只读范围外。

## P2 KeyService reads and navigation / P2 KeyService 读取与导航

`KeyService` now exposes OData/OEM metadata, bounded direct GETs and shared collection reads.
`nvmeof_key_policies` and `nvmeof_secrets` follow their own advertised collections through
existing KeyPolicy and Key readers. Empty links return nil items without a request; href,
pagination, inline members, duplicates and partial failures retain the shared contract.
Ten additional mappings produce **906 P / 10,674 U / 0 V**, so every declaration in
`schemas/keyservice.go` has a read-only candidate. KeyString remains uninterpreted and no
policy or key operation is introduced.

KeyService 已提供 OData/OEM、直接 GET 和服务集合读取。两条 NVMe-oF 导航复用既有 KeyPolicy
与 Key 读取器；空链接零请求，href、分页、内联、重复及部分失败保持共享契约。新增 10 项
映射为 906 P / 10,674 U / 0 V，keyservice.go 的所有声明均已有只读候选。KeyString 仍不
解释或使用，不执行策略或密钥操作。

## P1 SessionService reads / P1 SessionService 读取

`SessionService` now exposes exact UInt64 absolute/inactivity timeouts, enable flags,
ServiceEnabled, selected Status strings and OData/OEM metadata. Direct and service-collection
reads reuse bounded implementations. `sessions(client)` follows only the explicit Sessions
link, with nil links returning no items and no ServiceRoot discovery or constructed fallback.
Fifteen additional mappings produce **921 P / 10,659 U / 0 V**. SessionService.Update remains
the only unmapped declaration in this file. Password and Token stay outside the Session view.

SessionService 已提供精确 UInt64 超时、启用标志、ServiceEnabled、选定 Status 和 OData/OEM。
直接及服务集合复用有界实现；sessions(client) 仅跟随显式链接，空链接零请求，不使用
ServiceRoot 发现或构造回退 URI。新增 15 项映射为 921 P / 10,659 U / 0 V，Update 是该文件
唯一未映射声明。Password 和 Token 仍不进入 Session 类型化视图。

## P2 Settings read models / P2 Settings 只读模型

`Settings`, `MaintenanceWindow`, `OperationApplyTimeSupport` and `PreferredApplyTime` now have
read-only JSON decoders, with all ten apply-time constants. SettingsObject follows the pinned
custom Link extraction and is metadata only, never a PUT/PATCH operation. Both maintenance-window
methods return generic Resource values or Null without using inline Link data. Missing Messages
was corrected from Missing to Null to match Go's nil slice, with a regression test. Thirty-three
additional mappings produce **954 P / 10,626 U / 0 V**. At that batch boundary,
SettingsAttributes and its four helpers remained U; the next record completes their measured
JSON-backed contract.

Settings、MaintenanceWindow、OperationApplyTimeSupport 和 PreferredApplyTime 已提供只读
JSON 解码及全部十个常量。SettingsObject 按固定实现提取 Link，仅作元数据，不用于写操作。
两类维护窗口方法返回 Resource 或 Null，不使用链接内联数据。对照发现 Messages 缺失时
误用 Missing，已修正为符合 Go nil slice 的 Null 并添加回归测试。新增 33 项映射为
954 P / 10,626 U / 0 V。SettingsAttributes 及四个辅助方法待精确格式化和类型断言契约。

## P2 SettingsAttributes helpers / P2 SettingsAttributes 辅助方法

`SettingsAttributes::from_json` now supports String, Float64, Int and Bool for JSON-backed
maps. String reproduces Go `%v` exponent forms, nested containers and UTF-8 map-key ordering.
Missing numeric values return zero and fractional values truncate. Positive overflow is Int64
min on Linux and max on macOS; negative overflow is Int64 min on both. The implementation uses
`@async.platform` to reproduce the measured host-specific Go behavior. Go type-assertion
failures become checked ExpectedNumber errors without raw values. Five additional mappings produce
**959 P / 10,621 U / 0 V**, so every settings.go declaration has a candidate. Non-JSON Go values
and arbitrary fmt behavior outside the measured domain remain open.

SettingsAttributes::from_json 已支持四种辅助方法。String 对齐 Go %v 指数形式、嵌套容器和
UTF-8 键序；缺失数值返回 0，小数截断。正溢出在 Linux 为 Int64 最小值、macOS 为最大值，
负溢出均为最小值，实现通过 @async.platform 对齐各自主机的 Go 行为。Go 类型断言失败
翻译为不携带原始值的 ExpectedNumber。新增 5 项映射为 959 P / 10,621 U / 0 V，settings.go
所有声明均有候选实现。非 JSON Go 值及测量域外的任意格式化行为仍未闭合。

## P2 TaskService metadata and Tasks / P2 TaskService 元数据与 Tasks

`TaskService` now includes OData/OEM, Entity/RawData and the overwrite-policy type with Manual
and Oldest constants. `get_task_service` and `list_referenced_task_services` use bounded readers.
`TaskService::tasks` adds a typed collection view while the existing `Client::tasks` Field API
remains unchanged. Ten additional mappings produce **969 P / 10,611 U / 0 V**. Legacy Int32
and Field defaults are intentionally retained and recorded. Update and DeleteAllCompletedTasks
remain unmapped; no task monitor polling or mutation is introduced.

TaskService 已补全 OData/OEM、Entity/RawData 和 Manual/Oldest 策略枚举。直接 GET 与服务
集合复用有界读取器；TaskService::tasks 新增类型化集合视图，既有 Client::tasks Field API
不变。新增 10 项映射为 969 P / 10,611 U / 0 V。旧 Int32 和 Field 默认值差异明确保留并记录。
Update 与 DeleteAllCompletedTasks 未映射，不轮询 monitor 或修改任务。

## P2 Task metadata and navigation / P2 Task 元数据与导航

`Task` now includes OData/OEM, Entity, all 13 TaskState constants and a non-secret Payload view
with HttpOperation/TargetURI. `get_task` and `list_referenced_tasks` use bounded readers.
Typed `sub_tasks` and `created_resources` complement the unchanged legacy Field methods.
Twenty-four additional mappings produce **993 P / 10,587 U / 0 V**. Payload.HTTPHeaders and
Payload.JSONBody remain U because they may contain credentials. Legacy Int32 and Field defaults
remain explicit; no monitor polling or task mutation is introduced. The existing wrong-type
Payload regression now rejects on both implementations, with native InvalidResponse versus Go
JSON type errors; the 35-case regression summary is 9/21/5.

Task 已补全 OData/OEM、Entity、全部 13 个 TaskState 常量及仅含 HttpOperation/TargetURI 的
非秘密 Payload。直接 GET 与集合复用有界读取器，类型化 sub_tasks 和 created_resources 与
旧 Field 方法并存。新增 24 项映射为 993 P / 10,587 U / 0 V。HTTPHeaders 和 JSONBody 因可能
含凭据仍为 U。旧 Int32 和 Field 差异明确保留，不轮询 monitor 或修改任务。既有 Payload
错误类型用例现由双方拒绝，原生 InvalidResponse 与 Go JSON 类型错误仍不同，35 项回归为
9/21/5。

## P2 VirtualMedia metadata / P2 VirtualMedia 元数据

`VirtualMedia` now includes OData/OEM, Entity/RawData and all five enum types with their 24
constants. Existing direct and collection readers are reused. Typed `certificates` and
`client_certificates` complement the legacy Resource navigation without contacting Image URIs.
Thirty-four additional mappings produce **1027 P / 10,553 U / 0 V**. Password, InsertMedia
parameters and all media actions remain unmapped.

VirtualMedia 已补全 OData/OEM、Entity/RawData、五个枚举类型及全部 24 个常量。直接和集合
读取复用既有实现，类型化服务器/客户端证书导航与旧 Resource 导航并存，不访问 Image URI。
新增 34 项映射为 1027 P / 10,553 U / 0 V。Password、InsertMedia 参数及所有介质操作未映射。

## P2 BootOption metadata / P2 BootOption 元数据

`BootOption` now includes OData/OEM, Entity/RawData and RelatedItemCount with the fixed 64-bit
Go int zero default. Direct and collection reads reuse bounded implementations. `related_item`
follows only the top-level link array in order with duplicates and partial failures. Nine
additional mappings produce **1036 P / 10,544 U / 0 V**. Update and all boot-order or control
operations remain unmapped.

BootOption 已补全 OData/OEM、Entity/RawData 和 RelatedItemCount，缺失/null 按固定 64 位 Go int
零值处理。直接和集合读取复用有界实现；related_item 按顶层链接数组顺序读取，保留重复及部分
失败。新增 9 项映射为 1036 P / 10,544 U / 0 V。Update 和所有启动顺序/控制操作未映射。

## P2 SecureBoot metadata / P2 SecureBoot 元数据

`SecureBoot` now includes OData/OEM, Entity/RawData and all three enum types with nine constants.
Direct and collection reads reuse bounded implementations. Typed `secure_boot_databases` follows
the explicit collection while preserving the legacy Field method. Nineteen additional mappings
produce **1055 P / 10,525 U / 0 V**. Update, ResetKeys and all key/configuration changes remain
unmapped. Current and next boot state stay distinct.

SecureBoot 已补全 OData/OEM、Entity/RawData、三个枚举类型和九个常量。直接和集合读取复用
有界实现，类型化 secure_boot_databases 与旧 Field 方法并存，当前和下次启动状态不合并。
新增 19 项映射为 1055 P / 10,525 U / 0 V。Update、ResetKeys 和所有密钥/配置修改未映射。

## P2 SecureBootDatabase metadata / P2 SecureBootDatabase 元数据

`SecureBootDatabase` now includes OData/OEM, Entity/RawData through Resource, its reset
string enum with two constants, bounded direct/collection reads and typed certificate and
signature navigation. Nine additional mappings produce **1064 P / 10,516 U / 0 V**. Legacy
Field scalar defaults and null OEM presence differ from the reference; `/outside` remains
covered by S06. ResetKeys, AddCertificate, AddSignature and all key/database mutations remain U.
The pinned source declares no RawData member; independently fetched bytes remain in Resource.

SecureBootDatabase 已补全 OData/OEM、Resource 提供的 Entity/RawData、两个重置枚举常量、
有界直接/集合读取及类型化证书/签名导航。新增 9 项映射为 1064 P / 10,516 U / 0 V。
旧 Field 标量默认值与 null OEM 存在性仍有差异，/outside 继续适用 S06。ResetKeys、
AddCertificate、AddSignature 及所有密钥/数据库写操作保持 U；固定源码没有 RawData 字段，
独立响应原始字节仍由 Resource 提供。

## P2 Signature metadata / P2 Signature 元数据

`Signature` now includes OData/OEM, Entity/RawData through Resource, the registry string
alias and UEFI constant, bounded direct GETs and shared collections. Eight additional
mappings produce **1072 P / 10,508 U / 0 V**, giving every declaration in signature.go a
read-only candidate. Legacy scalar/null presence, `/outside`, complete JSON/error behavior
and GoFish scheduling remain differences or open work. Signature contents are caller data:
they are not verified, decoded, installed or used for authentication.

Signature 已补全 OData/OEM、Resource 提供的 Entity/RawData、注册表字符串别名、UEFI 常量、
有界直接 GET 和共享集合。新增 8 项映射为 1072 P / 10,508 U / 0 V，signature.go 所有声明均
有只读候选。旧标量/null 存在性、/outside、完整 JSON/错误及 GoFish 调度仍有差异或待办。
签名内容是调用方数据，不验证、解码、安装或用于认证。

## P3 SimpleStorage reads / P3 SimpleStorage 读取

`SimpleStorage` now covers every declaration in simplestorage.go: Devices, optional exact
UInt64 capacities, selected Status strings, OData/OEM, Entity/RawData through Resource,
bounded direct/collection reads and explicit Chassis/Storage links. Twenty additional mappings
produce **1092 P / 10,488 U / 0 V**. Null device members become zero structs; nil and empty
device lists remain distinct. The two links return existing selected ChassisInfo/Storage views,
not complete model parity. `/outside`, complete JSON/errors and GoFish scheduling remain open.

SimpleStorage 已覆盖 simplestorage.go 的全部声明：Devices、精确可空 UInt64 容量、选定 Status
字符串、OData/OEM、Resource 提供的 Entity/RawData、有界直接/集合读取及显式 Chassis/Storage
链接。新增 20 项映射为 1092 P / 10,488 U / 0 V。null 设备成员按零结构处理，nil 与空设备
列表保持独立。两条链接返回既有选定视图，不代表完整 Chassis/Storage 模型一致；/outside、
完整 JSON/错误和 GoFish 调度仍未闭合。

## Suspected defects awaiting evidence / 疑似缺陷的证据缺口

The [official numeric report](OFFICIAL-NUMBERS-01.md) ran eight identical inputs through both
DMTF references. Generic raw values are preserved, including PCIe lane 16777217 versus the
GoFish decoded 16777216. Comparable PCIe/Task typed validation, vendor coercion and field-domain
contracts remain unestablished. libredfish's int and long-long accessors also differ on the
large probe. These observations neither approve a numeric exception nor prescribe a getter.

官方八输入数值实测仍是通用入口证据；PCIe/Task 同形字段、转换及语义域未完成核实，不由
某个 getter 的结果制造一致或决定例外。本批普通 ActionInfo 数值实现不改变这些未决项。

The [EjectMediaActionInfo review](ACTION-INFO-ROUTING-01.md) reproduces GoFish choosing insert
metadata, and rejecting an eject-only annotation. Neither pinned official source establishes
a comparable VirtualMedia selector. The corresponding convenience method remains unmapped;
the caller-named annotation reader is not recorded as its compatible implementation.

弹出 ActionInfo 的 GoFish 选择已复现，但双官方对应选择器未建立契约，仍未满足规则。
对应便捷方法未映射，不将通用显式注解读取冒充该方法的一致实现。
