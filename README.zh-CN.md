# moonredfish

[English](README.mbt.md)

**0.2.0 版。** Mooncakes 安装命令、源码和本地 ZIP 的用法见[安装与示例](#安装与示例)。从 0.1.0 升级的变化见[变更记录](CHANGELOG.md)。

面向 **MoonBit native** 应用的小型 Redfish 资产清单客户端。个人维护，Apache-2.0
许可；不是 DMTF 认证产品，也不是 GoFish 的移植版。

GoFish 完整对齐的[计划与逐项矩阵](docs/GOFISH_PARITY.md)已形成待审核草案；
2026-11-16 已恢复单一 GoFish 行为对齐，见[账户修复](docs/gofish/READONLY-10.md)、
[ActionInfo 默认值与 Double 边界](docs/gofish/READONLY-11.md)、
[不支持元数据的发现行为](docs/gofish/READONLY-12.md)、
[类型化 Key 读取](docs/gofish/READONLY-13.md)、
[账户 Key 集合](docs/gofish/READONLY-14.md)、
[类型化 GET 与证书默认值](docs/gofish/READONLY-15.md)、
[直接类型化集合](docs/gofish/READONLY-16.md)、
[账户/角色导航与返回类型迁移](docs/gofish/READONLY-17.md)、
[服务单链接内联/GET/nil 生命周期](docs/gofish/READONLY-18.md)、
[证书 owner/Boot 集合与返回契约迁移](docs/gofish/READONLY-19.md)、
[证书位置/主体链接数组与部分结果](docs/gofish/READONLY-20.md)、
[类型化虚拟介质读取与 URI 契约](docs/gofish/READONLY-21.md)、
[虚拟介质集合与拥有者返回迁移](docs/gofish/READONLY-22.md)、
[Role nil 导航与账户 SNMP 元数据](docs/gofish/READONLY-23.md)、
[AccountService 策略类型化读取](docs/gofish/READONLY-24.md)、
[精确数值策略读取](docs/gofish/READONLY-25.md)、
[外部提供者核心视图及导航](docs/gofish/READONLY-26.md)、
[MFA 设置及证书集合](docs/gofish/READONLY-27.md)及 [39 项原始证据](docs/gofish/READONLY-01.md)。
当前子集支持不代表已与 GoFish 完整一致。新增 [DHCP/DNS/SLAAC 与接口策略读取](docs/gofish/READONLY-02.md)，
沿用现有 Field API，不应用网络配置。新增 [PCIe 设备/功能及显式拓扑读取](docs/gofish/READONLY-03.md)，
新增[启动配置、启动选项与 Secure Boot/数据库/签名读取](docs/gofish/READONLY-04.md)。
新增[任务服务、状态/进度/消息及子任务/已创建资源读取](docs/gofish/READONLY-05.md)。
新增[证书元数据/身份、服务/位置及系统/Boot/数据库/主体导航](docs/gofish/READONLY-06.md)。
新增[虚拟介质状态、系统/管理器集合及服务器/客户端证书读取](docs/gofish/READONLY-07.md)。
新增[动作参数元数据、允许值查询和显式注解读取](docs/gofish/READONLY-08.md)，不执行动作。
新增[账户/角色身份、状态、权限声明及显式链接读取](docs/gofish/READONLY-09.md)，不修改账户或推导有效权限。
默认值、严格解码等差异统一汇入[合并决策审阅](docs/gofish/DECISIONS.md)。

## 类型化硬件清单（0.2.0）

使用 `resource.system_info()`、`.chassis_info()`、`.manager_info()` 获取常用资产与健康字段。
`client.processors(system)`、`memory(system)`、`thermal(chassis)`、`power(chassis)`、
`sensors(chassis)` 按显式链接读取。现代子系统接口还可读取 Fans 和 PowerSupplies，
不猜测路径、不吞掉 403/404。所有选定属性使用 `Field[T]` 的 `Missing`、`Null`、`Value`
三态，缺失/null/零值可区分，未知状态字符串和完整原始 JSON 保留，不生成全量 schema。

```mbt
let system = @moonredfish.parse_resource("/redfish/v1/Systems/demo", {
  "Model": null,
  "ProcessorSummary": { "Count": 0 },
}).system_info()
assert_true(system.model is Null)
assert_true(system.serial_number is Missing)
assert_eq(system.processor_count.value(), Some(0))
```

运行 `moon run examples/hardware --target native` 可执行安全的离线示例；传入已授权的
HTTPS 目标可读取只输出数量的清单。可选认证使用与 session_inventory 相同的受保护环境
变量。单位、链接语义、现代资源范围及完整运行方式见[类型化清单指南](docs/INVENTORY.md)。
原始清单可能含私密硬件标识，共享前应审查和脱敏。这些类型化读取从 0.2.0 起提供。

## 扩展清单（0.2.0）

新增存储/磁盘/卷、以太网接口/物理网卡、日志服务/条目、固件清单及当前 BIOS Attributes
的选定只读视图。显式链接方法继续保留三态字段和每次操作的遍历预算；不加入固件更新、
BIOS 写入、日志清除或网络控制。运行 `moon run examples/extended --target native`
可看默认离线示例。具体 API、数值范围、隐私及模型边界见[类型化清单指南](docs/INVENTORY.md)。

## 已实现范围

- 使用系统根证书或调用方指定的 CA 文件验证 HTTPS。
- ServiceRoot 发现、Systems / Chassis / Managers，以及任意资源的只读 GET。
- 会话创建与删除；令牌仅保存在不透明客户端对象中，不主动打印。
- 集合分页、链接去重、循环检测与页数上限。
- 单次请求超时和响应正文大小限制；不跟随重定向，不自动重试。
- 保留原始 JSON，支持访问可选属性与 OEM 字段，不建立庞大的生成式 schema 框架。
- 0.2.0 使用合成夹具验证了部分 Swordfish 只读关系。存储组分别报告
  [显式声明的卷](docs/gofish/PUBLIC-EVIDENCE.md#declared-storage-group-volumes)和
  [LUN 到卷的映射](docs/gofish/PUBLIC-EVIDENCE.md#storage-group-volume-mappings)。
  对于卷，可读取[从该卷分配出去的池](docs/gofish/PUBLIC-EVIDENCE.md#pools-allocated-from-a-volume)以及
  [缓存来源和数据卷链接](docs/gofish/PUBLIC-EVIDENCE.md#declared-volume-cache-links)。

**边界：仅清单读取与认证生命周期。** 不提供电源重启、固件更新、账户修改、PATCH，
也不提供任意 POST / DELETE。不支持存储写操作、事件订阅、任务轮询或 Basic 认证。
本 SDK 不承诺完整符合 Swordfish 规范或与任何厂商完全兼容。当前验证仅使用本地合成 HTTP / HTTPS 服务，未连接真实 BMC。
会话创建会改变服务端状态，不能视为纯粹的只读操作。

运行 `moon run examples/version_inventory --frozen --target native`，可从内存快照列出
固件和软件版本、报告状态及关联资源 URI。
同一示例也能读取合成归档，列出每个固件条目报告的 `Active`、`Staged` 以及它明确关联的部件。

```sh
moon run examples/version_inventory --frozen --target native -- --archive tools/fixtures/firmware-related-items.json
```

以下离线示例逐条读取合成日志，分别显示事件发生时间、记录创建时间、生成器、传感器编号和条目声明的来源 URI。

```sh
moon run examples/log_metadata --frozen --target native -- \
  tools/fixtures/power-cooling-locations.json \
  /redfish/v1/Chassis/rack/LogServices/SEL
```

从合成归档读取系统的内存域、内存块和交错条目声明的 DIMM 引用。示例以 MiB 显示容量，分别列出域支持的镜像和备用能力，以及每个块自身报告的保护标志和介质位置。域和块各有一行运行与健康状态。省略的字段显示为 `not reported`，显式空值显示为 `null`。

```sh
moon run examples/memory_domains --frozen --target native -- \
  tools/fixtures/system-memory-domains.json /redfish/v1/Systems/host
```

0.2.0 包含以下两条网络报告命令。可在已备好依赖的源码目录直接运行，或按[离线 ZIP 准备步骤](docs/INVENTORY.md#running-the-network-reports-from-a-local-zip)在解包目录运行。

从归档中选定一个端口，以 JSON 读取物理宽度、当前速率和链路配置。每一行保留该行声明的支持速率、自动协商标志和允许的速率／宽度配对。[输出字段与示例](docs/INVENTORY.md#saved-port-capabilities-as-json)

```sh
moon run examples/port_speeds --frozen --target native -- --port-capabilities-json \
  tools/fixtures/adapter-port-capabilities.json /redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1
```

从一条已保存的网络功能记录导出 JSON，一次读取虚拟功能数量、支持的协议、Ethernet 和 InfiniBand 的 MTU，以及各方向的限速。[报告字段说明](docs/INVENTORY.md#saved-network-function-capabilities-as-json)

```sh
moon run examples/port_speeds --frozen --target native -- --function-capabilities-json \
  tools/fixtures/function-assignable-port-counts.json /redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/1
```

## 安装与示例

当 Mooncakes 列出 0.2.0 后，在调用方模块中运行以下命令：

```sh
moon add pangbit/moonredfish@0.2.0
```

上架前可在 0.2.0 源码目录运行示例，或[使用本地 0.2.0 ZIP](docs/INVENTORY.md#running-the-network-reports-from-a-local-zip)。需要保留旧版的应用可继续固定依赖 `pangbit/moonredfish@0.1.0`。

0.2.0 要求 native MoonBit 1.0.0-rc1 或更新版本，依赖 `moonbitlang/async` 0.22.1。
在 macOS arm64 或 Linux x86_64 上复现 CI 的固定编译器，可运行：

```sh
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- '1.0.0-rc1+3c0520448'
export PATH="$HOME/.moon/bin:$PATH"
moonc -v
```

版本输出的首项应为 `v1.0.0-rc1+3c0520448`。网络和 TLS 直接复用官方 async 库。
Linux CI 需要 OpenSSL 与 zlib 开发包，平台依赖见
[async 项目](https://github.com/moonbitlang/async)。

在源码目录运行完全离线的示例：

```sh
moon run examples/offline --target native
```

要离线查看存储健康，可运行[已保存的存储健康示例](docs/INVENTORY.md#saved-storage-health)。示例列出服务的组、连接和端点，再显示所选存储组声明的卷。

在 0.2.0 模块根目录运行 `moon run examples/inventory_snapshot --target native`，可从合成服务根
盘点 CPU 和 DIMM、RAID 成员盘与热备盘，以及机箱温度。沿 PCIe 设备及其功能的链接，还能找到同一 RAID 卷中的两块盘。示例通过
`Client::from_inventory` 读取内存快照。系统存储集合有两页，中间一个子系统返回 404；
`system.storage(client)` 报告其 URI，仍依次返回磁盘柜和 RAID 阵列。
磁盘柜内另有一块盘返回 404，`storage.drives(client)` 报告该盘 URI，保留其余两块盘，示例继续盘点 RAID 卷。
一个已声明的系统和一个机箱分别返回 404。
`client.list_systems(root)` 和 `client.list_chassis(root)` 各自报告失败 URI。
示例继续读取可用系统的硬件和可用机箱的进风温度，再沿机箱链接读取两页合成事件日志。
一个条目缺失时，仍会显示告警与恢复记录的创建时间、级别和摘要。

定位 DIMM 缺页时，可调用 `system.memory_with_page_diagnostic(client)`。它返回原部分清单和可选
诊断，给出失败页的页码、不带查询串的路径和原因；成员失败仍保留在原结果中，不增加请求。
若需恢复包含不透明游标的精确续页 URI，可参考
[缺页示例](examples/inventory_snapshot/continuation_wbtest.mbt)，离线追踪传给
`Client::from_inventory` 的完整未修改映射。

### 读取已保存的归档

```sh
moon run examples/inventory_snapshot --frozen --target native -- --archive snapshot.json --json
```

只读所选本地文件，不连接设备。归档可查看 CPU/DIMM、RAID 成员与专用热备，以及机箱健康和
温度。`--json` 输出脱敏、带版本的结构化报告；省略它则输出文本。`--include-direct-drives`
单独列出存储子系统自己声明的磁盘，不改变卷的盘角色。`--include-storage-hosts`
另读根 `StorageSystems` 中主机自己声明的存储，不混入普通系统或根存储。
`--include-storage-services` 单独显示 Swordfish 存储服务直接声明的卷。缺少响应是「未捕获」，归档中的标准
错误响应是「不可读」；两者均不等同于设备实际返回 HTTP 404。

脚本可加 `--require-captured`：已尝试的归档读取不完整时保留报告并返回状态码 2。
未声明的可选链接不算读失败，成功也不代表已覆盖整个服务。
[归档格式与限制](docs/INVENTORY.md#reading-a-local-inventory-archive)

### 比对两份已保存的归档

```sh
moon run examples/drive_snapshot_diff --frozen --target native -- --archives earlier.json later.json --volume /redfish/v1/Storage/catalog/B/Luns/primary --json
```

两份归档应来自同一个服务，并使用相同的调用方标签。要比对存储子系统磁盘而不是卷角色，
去掉 `--volume` 并传入已知的 Storage URI。报告分别记录声明变化和捕获状态；角色未报告时
不推断移除，也不推断物理换盘。可同样加 `--require-captured`，在选定比较不完整时保留输出并返回
状态码 2。[比对格式与判读边界](docs/INVENTORY.md#comparing-drive-snapshots)

依赖已缓存时，可运行 `python3 tools/test_packaged_inventory.py` 和
`python3 tools/test_packaged_inventory.py --drive-diff`。这两个命令会用本地 ZIP 在独立调用方
模块验证合成快照和实际文件入口，不会访问设备。

### 在 native 应用中使用 SDK

添加依赖后，在调用方的 `moon.pkg` 中导入 `pangbit/moonredfish`。
英文文档包含编译检查过的最小解析示例。

native 异步应用创建 `Client::new("https://bmc.example.invalid")`，再调用
`service_root()`、`systems()`、`chassis()`、`managers()`、`get(path)` 或
`members(path)`。
`members` 只返回成员 URI，清单方法会继续逐一获取资源。

```sh
# 仅在已获得目标设备访问授权时使用。此示例为匿名 HTTPS 请求。
moon run examples/inventory --target native -- https://authorized-bmc.example.invalid
```

### 0.2.0 的作用域会话

0.1.0 SDK 提供 `login` 和 `logout`，由调用方管理会话。0.2.0 可继续使用原有的 `Client::new` 参数，并新增 `with_session`。如果调用方穷举了 `RedfishError`，升级时需要处理新增分支。[迁移示例](CHANGELOG.md)

认证应用可以使用 `with_session(username, password, body)`：正常返回、异常或取消时
都会尝试退出，完成清理后才返回 body 结果。清理屏蔽异步取消，但仍受 `timeout_ms`
限制。body 与清理同时失败时，清理错误优先；退出失败会保留本地会话，供调用方明确重试。
不要在 body 中修改会话，也不要并发共享该客户端。重叠的登录/退出调用会返回
`SessionBusy`，避免重复发起生命周期请求。

需要手动控制时，由应用提供凭据调用 `login(username, password)`，读取后调用
`logout()`，并自行处理异常与取消清理。库不后台重新登录，
基础登录/退出方法也不会自动退出会话。登录从 ServiceRoot 的 `Links.Sessions` 发现集合，
不必访问 SessionService；缺少该链接或根访问返回 401/403 时才使用标准路径
`/redfish/v1/SessionService/Sessions`。不安全或格式错误的已声明链接会被拒绝，不会
静默替换。登录响应的 Location 必须是所选集合的直接成员。发现路径还必须以 `/Sessions`
结尾（可有尾随 `/`），避免错误链接将登录或退出指向 Systems 等非会话集合。
这是刻意保留的兼容性限制，不常规的集合名称会被拒绝。同一客户端的登录/退出必须串行，且不可与该客户端其他请求重叠。
登录失败或取消时，远端可能已经创建会话，只是响应尚未返回。不要自动重试；应通过
已授权的管理工具检查会话状态。

0.2.0 新增 `examples/session_inventory` 示例。
该示例从应用环境读取 `REDFISH_USERNAME`、`REDFISH_PASSWORD` 和可选的
`REDFISH_CA_FILE`，通过 HTTPS 获取清单，只打印数量，并在成功、失败或取消时尝试退出
会话（通过 `with_session`）。清理请求仍受超时限制且可能失败；退出失败会令示例报错，不会宣称清理成功。
环境变量可避免把密码放在命令行参数中，但不是密钥保险库：应保护启动进程，且不要提交
`.env` 文件。

```sh
# 由可信启动器提供环境变量，不要在此处粘贴密码。
moon run examples/session_inventory --target native -- https://authorized-bmc.example.invalid
```

下方 mock 脚本会使用合成凭据和本地 TLS 服务运行这个真实示例入口，覆盖清单读取失败
后的退出路径。审阅认证流程不需要连接真实设备。

## 安全默认值与限制

- 构造客户端不会发起连接。默认只允许 HTTPS；只有显式设置
  `allow_loopback_http=true` 才能访问本机回环 HTTP mock。不提供跳过 TLS 验证的选项。
  `ca_file=...` 可指定由应用管理的 PEM CA 文件。
- 自动访问的链接必须为同源 `/redfish/v1` 相对路径。拒绝绝对 URL、编码的路径片段、
  路径穿越、片段标记、反斜杠和控制字符；查询串允许百分号编码。
  这是有意选择的严格子集，可能拒绝部分厂商返回的合法但不受支持的 URI。
- 默认单次请求 10 秒超时、正文最多 4 MiB、集合最多 100 页。每次请求后关闭连接，
  无连接池和缓存。`members`、`systems`、`chassis`、`managers` 还为整个操作共享
  60 秒截止时间（`operation_timeout_ms`）、10,000 个唯一成员上限（`max_members`）
  和 16 MiB 累计响应正文预算（`max_total_response_bytes`）。这是传输量限制，
  不是精确堆内存限制。超限分别返回 `OperationTimeout`、`MemberLimit` 或
  `TotalResponseTooLarge`，不返回部分结果。清单预算包含根发现、所有分页和成员 GET，
  每次调用独立计量。分页不是快照：服务端变化仍可能造成遗漏；nextLink 查询串保持不透明，
  去重不等于保证快照一致性。
- GET 非 2xx 状态返回 `HttpStatus(status)`，不会在错误中包含响应正文。
  显式设置 `detailed_errors=true` 可获得 `DetailedHttpStatus(info)`，包含状态码、
  标准 `error.code` 及最多 16 个去重的 ExtendedInfo `MessageId`。每个标识最多保留
  256 个 ASCII 标识字符，不保留自由文本消息、参数、解决建议、响应头或正文。
  标识仍来自服务端，不保证可安全公开。默认的 `HttpStatus` 行为不变；这不是完整的
  消息注册表解码器。JSON 必须是合法 UTF-8 且不可含重复键；网络与 TLS 错误保持
  官方 async 库的错误类型。
- 缺失属性保持缺失，不编造默认值。原始 `Resource.json` 可能包含私密资产信息，
  应用在记录或分享前必须脱敏。不要提交真实凭据、令牌、硬件标识、内网主机名或抓包。

## 验证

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

集成脚本需要 Python 3 和 OpenSSL，只在动态分配的回环端口启动合成服务，并临时生成
自签名证书。覆盖登录/退出、发现、分页去重、不安全链接及重定向拒绝、非法 JSON、
HTTP 错误、正文/页数/时间限制、不可信证书、主机名不匹配的拒绝与指定 CA 的 HTTPS 成功路径；同时检查认证示例的
成功/失败退出流程，并断言其输出不包含凭据、令牌或响应正文。
该脚本的所有凭据与设备信息均为合成数据。脚本不访问真实设备或外部测试服务。
请通过 Python 脚本运行，不要单独启动 `examples/integration`。

SDK 审阅工作流在 Linux x86_64 和 macOS arm64 上检查并构建 native 代码，运行系统发现、
清单快照、DIMM 分页、处理器、卷成员/专用热备和机箱传感器六份内存测试，再在独立调用方模块
验证包内清单及存储子系统、卷角色的归档比对。
远端结果请查看对应提交的工作流记录。
真实设备互通、其他平台和 Redfish 完整符合性均需独立验证。

## 对照项目与设计取舍

- [DMTF Redfish](https://www.dmtf.org/standards/redfish)：协议参考。
- [GoFish](https://github.com/stmcginnis/gofish)，BSD-3-Clause：成熟 Go 客户端，覆盖
  Redfish / Swordfish、大量强类型资源和操作。moonredfish 对照其客户端、发现和清单
  使用方式，但未复制其源码，不继承其覆盖范围、品牌或兼容性承诺，也不兼容其 API。
- [moonbitlang/async](https://github.com/moonbitlang/async)，Apache-2.0：提供 HTTP、
  网络、TLS、取消与超时，避免重复开发底层能力。

当前发布范围是只读清单。完整 GoFish 目标包含全部公开类型化能力，原始 JSON 不替代
缺失 API；后续按对齐计划分批实施和审阅。

独立格式检查可运行 `python3 tools/test_reference.py`：下载 7 个 SHA-256 固定的
DMTF 公开 mockup，在本机回环服务上测试。这是需要联网的可选本地检查。
下方 GoFish 对照使用同一批输入。
范围与版权归属见 [docs/REFERENCE.md](docs/REFERENCE.md)，不代表真实设备验证。

小范围同场对照可运行 `python3 tools/test_gofish.py`，需要 Go 1.21+（已验证 Go 1.24.0）。
它将选定资产字段同时对照 GoFish v0.27.0 和固定原始样例，再在合成回环服务上验证共同的
分页、错误、会话与 TLS 行为。GoFish 仅是测试依赖，不是 MoonBit 库的运行时依赖。
第二阶段另运行 `python3 tools/test_extended.py`，对照存储、网络、日志、固件和 BIOS 字段。
对照结果、刻意保留的差异和局限见 [docs/COMPARISON.md](docs/COMPARISON.md)。

精简的可复现审阅步骤见 [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md)。

贡献说明、安全政策见 [CONTRIBUTING.md](CONTRIBUTING.md)、[SECURITY.md](SECURITY.md)，
许可全文见 [LICENSE](LICENSE)。
