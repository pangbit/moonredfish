# Changelog / 变更记录

## 0.2.0 (unreleased / 未发布)

All 10 `RedfishError` variants from 0.1.0 remain. Version 0.2.0 adds
`ParameterNotFound`, `ActionInfoNotSupported`, `DetailedHttpStatus`, `NotModified`,
`MemberLimit`, `TotalResponseTooLarge`, `OperationTimeout` and `SessionBusy`.
Update exhaustive matches when upgrading. A consumer handling a general `Error`
can handle a particular status and rethrow the original error in both fallback arms.

0.1.0 的 10 个错误变体全部保留。升级时请更新穷举匹配。处理通用 `Error` 的调用方可单独
处理所需状态，再分别原样抛出其余 SDK 错误和其他来源的错误，保留类型及附带数据。

```mbt
fn inventory_error(err : Error) -> String raise {
  match err {
    @moonredfish.HttpStatus(404) => "resource unavailable"
    @moonredfish.RedfishError::_ as e => raise e
    other => raise other
  }
}
```

- Export a saved Port or NetworkDeviceFunction as JSON with the bundled `examples/port_speeds` example. / 随包示例支持导出已保存端口或网络功能的 JSON 报告。[Offline ZIP setup / 离线 ZIP 用法](docs/INVENTORY.md#running-the-network-reports-from-a-local-zip)

- Add the SimpleStorage read model with Devices, exact nullable UInt64 capacities,
  direct/collection reads and independent Chassis/Storage navigation. / 新增 SimpleStorage
  只读模型，包含 Devices、精确可空 UInt64 容量、直接/集合读取及独立 Chassis/Storage 导航。

- Add Signature OData/OEM, the UEFI registry enum, direct/collection reads and exact response
  bytes without interpreting or applying signature contents. / 新增 Signature OData/OEM、
  UEFI 注册表枚举、直接/集合读取和原始响应字节，不解释或应用签名内容。

- Add SecureBootDatabase OData/OEM, two reset enum constants, direct/collection reads and
  typed certificate/signature navigation; key and certificate writes remain unimplemented.
  / 新增 SecureBootDatabase OData/OEM、两个重置枚举常量、直接/集合读取及类型化证书/签名导航；
  密钥与证书写操作仍未实现。

- Add SecureBoot OData/OEM, three enum types and nine constants, plus direct/collection and
  typed SecureBootDatabases navigation. / 新增 SecureBoot OData/OEM、三个枚举类型和九个常量，
  以及直接/集合和类型化 SecureBootDatabases 导航。
- Add BootOption OData/OEM, RelatedItemCount, direct/collection reads and RelatedItem
  navigation. / 新增 BootOption OData/OEM、RelatedItemCount、直接/集合读取和 RelatedItem 导航。
- Add VirtualMedia OData/OEM, five enum types and all 24 associated constants, plus typed
  server/client certificate navigation. / 新增 VirtualMedia OData/OEM、五个枚举类型和全部
  24 个关联常量，以及类型化服务器/客户端证书导航。
- Add Task OData/OEM, all 13 TaskState constants, non-secret Payload metadata and direct,
  collection, SubTasks and CreatedResources reads. / 新增 Task OData/OEM、全部 13 个
  TaskState 常量、非秘密 Payload 元数据，以及直接、集合、SubTasks 和 CreatedResources 读取。
- Add TaskService OData/OEM, overwrite-policy enums, direct/collection reads and typed Tasks
  navigation while retaining legacy numeric and Field contracts. / 新增 TaskService OData/OEM、
  覆盖策略枚举、直接/集合读取和类型化 Tasks 导航，保留既有数值与 Field 契约。
- Add SettingsAttributes String/Float64/Int/Bool helpers with Go-compatible formatting,
  UTF-8 map ordering, numeric conversion and checked type errors. / 新增 SettingsAttributes
  String/Float64/Int/Bool 辅助方法，对齐格式化、UTF-8 映射键序、数值转换和受检类型错误。
- Add Settings, MaintenanceWindow, OperationApplyTimeSupport and PreferredApplyTime read models,
  ten apply-time constants and maintenance-window navigation. / 新增 Settings、MaintenanceWindow、
  OperationApplyTimeSupport 和 PreferredApplyTime 只读模型、十个应用时间常量和维护窗口导航。
- Add SessionService timeouts, enable flags, Status and OData/OEM reads, plus direct/collection
  and explicit Sessions navigation. / 新增 SessionService 超时、启用标志、Status 和
  OData/OEM 读取，以及直接/集合和显式 Sessions 导航。
- Add KeyService metadata, direct/collection reads and NVMe-oF policy/secret collection
  navigation using the existing typed models. / 新增 KeyService 元数据、直接/集合读取及
  基于既有类型模型的 NVMe-oF 策略/秘密集合导航。
- Add the complete read-only KeyPolicy model, six typed allow lists, direct/collection reads
  and all ten remaining enum constants. / 新增完整 KeyPolicy 只读模型、六类类型化允许列表、
  直接/集合读取及全部十个剩余枚举常量。
- Complete Key OData/OEM metadata and enum domains with 24 constants, typed NVMe-oF fields
  and exact response bytes. / 补全 Key OData/OEM 元数据和包含 24 个常量的枚举域，
  使用类型化 NVMe-oF 字段并保留原始响应字节。
- Read all three non-secret ACME fields and 17 non-secret CSR fields, including nullable Int64
  key length and enum/string arrays, without exposing key or password material. / 新增 ACME
  三项及 CSR 十七项非秘密字段读取，包含可空 Int64 密钥长度和枚举/字符串数组，不暴露密钥或密码材料。
- Add typed CertificateService, CertificateLocations and non-secret CertificateEnrollment reads,
  direct collections, resolved singleton links and certificate navigation. / 新增类型化
  CertificateService、CertificateLocations 和非秘密 CertificateEnrollment 读取、直接集合、
  已解析单链接及证书导航。
- Complete Certificate OData/OEM metadata and all 30 format/usage/key-usage constants, and
  preserve exact response bytes through `Resource::raw_data()`. / 补全证书 OData/OEM 元数据
  及全部 30 个格式/用途/密钥用途常量，并通过 Resource::raw_data() 保留原始响应字节。
- Add eager `ClientConfig` connection with imported sessions, service-capability AutoExpand,
  cached ServiceRoot and native context entry points. / 新增基于 ClientConfig 的 eager 连接，
  支持导入会话、服务能力 AutoExpand、ServiceRoot 缓存和原生 context 入口。
- Add typed session metadata and direct/collection reads with all nine SessionTypes constants,
  without exposing password or token fields. / 新增会话元数据及单资源/集合读取和全部九种
  SessionTypes 常量，不暴露密码或令牌字段。
- Add bounded raw GET responses with custom headers, ServiceRoot defaults, exact success
  statuses and 304 response preservation. / 新增有界原始 GET 响应，支持自定义请求头、
  ServiceRoot 默认值、精确成功状态及 304 响应保留。
- Add API filters, grouped query options and collection expand/fallback with client defaults
  and baseline continuation behavior. / 新增 API 查询过滤、分组查询选项和集合展开/回退，
  保留客户端默认值及基线 continuation 行为。
- Add conditional reload/refresh with `If-None-Match`, original-resource preservation, 304
  `NotModified` handling and 412 classification. / 新增条件 reload/refresh，支持
  If-None-Match、保留原资源、304 NotModified 处理和 412 分类。
- Capture JSON/HTTP ETags and expose quote stripping, match flags and conditional `If-Match`
  headers without changing parsed JSON. / 捕获 JSON/HTTP ETag，支持去引号、匹配开关和
  If-Match 条件头，同时保持原始 JSON 不变。
- Add `Link`, `Links` and `LinksCollection` with permissive parsing, ordered conversion and
  exact Int64 counts, shared with existing collection navigation. / 新增 Link、Links 和
  LinksCollection，提供宽松解析、顺序转换和精确 Int64 计数，并复用到现有集合导航。
- Add public `ResolvedLink` and generic consume-once singleton resolution, sharing one bounded
  implementation across AccountService, CertificateService and CertificateLocations. /
  新增公开 ResolvedLink 和通用 consume-once 单链接解析，三个服务单链接共享同一有界实现。
- Add native `CollectionError`, generic typed-object/collection readers and a compatibility
  alias for `KeyCollection`, removing its duplicate paginator. / 新增原生 CollectionError、
  通用对象/集合读取和 KeyCollection 兼容别名，移除重复分页器。
- Record the approved native semantic-mapping contract and S01–S06 compatibility safety
  exceptions. / 记录已批准的原生语义映射契约及 S01–S06 兼容安全例外。
- Restore aggregate response-byte and operation-deadline enforcement for service singleton GETs,
  and clarify whole-call versus partial collection result contracts. / 恢复服务单链接 GET 的
  累计响应正文与操作期限限制，并澄清整体失败与部分集合结果契约。
- Add typed read-only account and role inventory, Key reads and Key collection navigation.
  / 新增类型化账户、角色、Key 只读清单和 Key 集合导航。
- Align selected ActionInfo defaults, number decoding and unsupported-annotation errors with GoFish.
  / 对齐选定 ActionInfo 默认值、数值解码和不支持注解的错误行为。
- Add typed resource GETs and direct account, role and certificate collection readers.
  / 新增类型化资源 GET 及账户、角色、证书的直接集合读取。
- Preserve partial results in account, role, certificate and VirtualMedia navigation.
  Align inline service discovery and selected singleton lifecycles with GoFish.
  / 保留账户、角色、证书和虚拟介质导航的部分结果，对齐内联服务发现与选定单链接生命周期。
- Add typed VirtualMedia reads and SNMP metadata. Enforce aggregate byte and operation deadline
  limits when reading an account's role. / 新增虚拟介质类型化读取与 SNMP 元数据，
  账户角色读取继续受累计响应字节和操作期限限制。
- Read account policy fields and external account provider settings, including exact 64-bit
  numeric fields and inline AccountService resources. / 新增账户策略与外部账户提供者只读视图，
  包含精确 64 位数值字段和内联 AccountService 资源。
- Read six MFA settings views and two certificate collections. Match GoFish's case-folded names,
  input order and null behavior for the selected fields. / 新增六个 MFA 只读视图和两处证书集合，
  对齐选定字段的大小写匹配、输入顺序与 null 语义。
- Record historical comparison results and reproduction commands in the [public evidence summary](docs/gofish/PUBLIC-EVIDENCE.md).
  / 在[公开验证记录](docs/gofish/PUBLIC-EVIDENCE.md)汇总历史对照结果与复现命令。

- Add selected ActionInfo/parameter metadata, first-match allowable-value queries and bounded
  reads of explicitly named action annotations. Compare 32 cases against pinned GoFish.
  Reproduce EjectMediaActionInfo routing in two read-only cases; audit both fixed DMTF sources
  and retain the unresolved exception gate because comparable selector coverage is absent.
- 新增 ActionInfo/参数选定元数据、首次匹配值查询和显式动作注解的有界读取，完成 32 个对照。
  两个只读场景复现弹出 ActionInfo 链接选择；审阅两个固定 DMTF 源码，因可比较选择器未覆盖，
  仍不宣布例外，不加入对应兼容便捷方法或执行动作。

- Add selected VirtualMedia metadata and advertised action-support flags, with System/Manager
  collections and separate server/client certificate reads. Record 30 pinned GoFish comparisons
  and consolidate outstanding decisions; no image fetch, action execution or numeric-contract change.
- 新增虚拟介质元数据、动作声明标志、系统/管理器集合及分开的服务器/客户端证书读取。
  记录 30 个固定 GoFish 对照并合并待决事项；不访问映像、不执行动作、不修改数值契约。

- Add selected Certificate/CertificateIdentifier reads and six bounded navigation APIs,
  including separate System/Boot collections and Secure Boot database certificates.
  Run eight same-input numeric probes through both pinned DMTF implementations and
  existing typed adapters; publish generic-reader/accessor coverage limits, with no
  verified typed-behavior exception or numeric-contract change.
- 新增证书与身份读取及六条有界导航，区分系统与 Boot 集合并接通安全启动数据库。
  八个数值输入已在两个固定 DMTF 实现和既有类型化适配器实际运行；公开通用读取及
  getter 的覆盖限制，不宣布类型化行为例外，不修改数值契约。

- Add read-only TaskService/Task/Message views and four bounded navigation APIs, with
  task state/progress/message and request-trace comparisons. Retain defaults, uint range,
  eager-decoding and partial-result differences; no task monitor polling or controls.
  Record the user-approved two-DMTF defect exception gate; no verified exception yet.
- 新增任务服务、任务和消息只读视图及四条有界导航，对照状态/进度/消息和请求轨迹；
  保留默认值、整数范围、整对象解码和部分结果差异，不轮询或控制任务。
  记录用户确认的双 DMTF 缺陷例外门槛，目前尚无已核实例外。

- Add read-only Boot, BootOption, SecureBoot, SecureBootDatabase and Signature views
  with four bounded navigation APIs. Compare both GoFish BootOptions entry points;
  retain presence, strictness and inline-data differences. Review upstream issues and
  verify raw annotations/current Boot versus Settings without any control calls.
- 新增启动配置、启动选项、安全启动、数据库和签名只读视图及四条有界导航，
  对照 GoFish 两条 BootOptions 入口；保留三态、严格解码与内嵌数据差异。
  核对上游 issues，定向验证注解/原始数据和当前 Boot 与 Settings 的区分，不执行控制。

- Add selected read-only PCIeDevice/PCIeFunction/PCIeInterface views and five explicit
  system/chassis/device/function navigation APIs. Reuse bounded link-array traversal;
  verify reference source priorities and record vendor numeric/partial-result differences.
- 新增 PCIe 设备、功能和接口选定视图及五条显式导航 API，复用有界链接数组遍历；
  对照固定参考的来源优先级，保留厂商数值转换、默认值及部分结果差异并合并审阅建议。

- Add typed read-only Ethernet DHCPv4/DHCPv6, SLAAC, DNS and interface policy fields,
  nested raw-JSON retention and owner-link differential verification. Keep unresolved
  default/null-element behavior explicit; no configuration writes or full-parity claim.
- 新增以太网 DHCPv4/DHCPv6、SLAAC、DNS 与接口策略类型化读取，保留嵌套原始 JSON，
  补充显式链接差分验证；默认值和 null 成员差异继续开放，不执行配置写入。

- Preserve wire JSON numeric spelling and reject fractional counts/capacities hidden by
  floating-point rounding. Existing integer ranges and integral decimal/exponent behavior
  remain unchanged. Add 39 read-only differential cases, item-level evidence and open
  GoFish compatibility decisions; no full-parity claim, device controls or publication.
- 保留 HTTP JSON 数字原文，修复浮点舍入掩盖非整数容量/数量的问题；既有范围与数学整数
  拼写规则不变。新增 39 个只读差分场景、逐项证据及待决兼容取舍，不宣称完整对齐。

- Added bounded read-only Storage/Drive/Volume, EthernetInterface/NetworkAdapter,
  LogService/LogEntry, SoftwareInventory and current BIOS attribute views and explicit
  link readers. Added a count-only example, three-state/budget regression checks and
  pinned DMTF/GoFish comparisons. No device-control APIs or registry publication.
- 新增有界的存储/磁盘/卷、网络、日志、固件和当前 BIOS 属性只读视图及显式链接 API；
  补充仅输出数量的示例、三态/预算回归及 DMTF/GoFish 对照，无设备控制或 registry 发布。

- Add typed System/Chassis/Manager, Processor/Memory, legacy Thermal/Power and modern
  Sensor/Fan/PowerSupply inventory views with raw JSON, explicit Missing/Null/Value
  semantics and bounded advertised-link traversal. / 新增类型化资产/健康视图，保留原始
  JSON，明确三态值，并以受限请求跟随显式链接。
- Add an offline/HTTPS hardware example, focused value/link regression tests, expanded
  pinned DMTF/GoFish comparison and bilingual inventory guide. / 新增硬件示例、聚焦回归、
  扩展固定参考对照及双语说明。仍未验证真实 BMC；未发布到 Mooncakes。


- Add a pinned GoFish comparison for selected DMTF inventory fields and shared synthetic HTTPS/session/error behavior.
- 新增固定版本 GoFish 同场对照，验证选定 DMTF 清单字段和共同的合成 HTTPS、会话及错误行为。

- Reject session discovery targets outside an explicit Sessions collection before sending credentials.
- 发送认证请求前拒绝不明确指向 Sessions 集合的发现链接。

- Add a hash-pinned independent DMTF mockup check without vendoring third-party documents.
- 新增固定哈希的独立 DMTF mockup 检查，不在项目中分发第三方原始文档。

- Add cancellation-safe scoped sessions, lifecycle overlap protection and explicit logout retry/expiry tests.
- 新增取消安全的作用域会话、生命周期并发保护，以及退出重试/过期验证。

- Discover the login collection through ServiceRoot Links.Sessions and validate logout against that collection.
- 从 ServiceRoot Links.Sessions 发现会话集合，并据此约束退出目标。

- Bound complete collection/inventory operations by deadline, unique members and total response bytes.
- 为完整集合/清单操作增加总时限、唯一成员数和累计响应正文上限。

- Add opt-in bounded Redfish error codes and MessageId diagnostics without retaining free-form bodies.
- 新增可选的有限 Redfish 错误代码与 MessageId 诊断，不保留自由文本正文。

- Add an authenticated HTTPS inventory example with bounded session cleanup on exit.
- Exercise the example's success/error cleanup and output redaction with synthetic TLS fixtures.
- Add explicit hostname-mismatch rejection to the TLS integration test.
- Add concise bilingual acceptance instructions; registry releases remain maintainer-operated.

新增带会话清理的认证 HTTPS 清单示例，验证成功/失败清理和输出脱敏，补充 TLS 主机名
不匹配拒绝测试及精简双语验收说明。此部分尚未发布，Mooncakes 发布由维护者手动执行。

## 0.1.0 — 2026-11-10

- Native read-only Redfish inventory, safe link handling and bounded pagination.
- Session lifecycle, verified TLS, per-request timeout and body-size limits.
- Offline and HTTPS inventory examples; synthetic HTTP/HTTPS integration tests.
- English and Simplified Chinese documentation.

原生只读清单、安全链接和有限分页；会话生命周期、TLS 验证、请求超时及正文限制；
离线与 HTTPS 示例、合成 HTTP/HTTPS 集成测试；中英双语文档。该初版仅覆盖只读清单与会话生命周期，不宣称真实 BMC 兼容。
