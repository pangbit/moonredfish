# Reproducible acceptance / 可复现验收

This is an engineering review of the documented inventory subset, not a Redfish
certification or a claim of vendor compatibility.
以下是已声明清单子集的工程验收，不代表 Redfish 认证，也不声明厂商兼容性。

## Automated SDK review / SDK 自动审阅

Pushes to `main` or `release/sdk-review-ci` and pull requests targeting either branch
run the [native review workflow](https://github.com/pangbit/moonredfish/blob/main/.github/workflows/ci.yml) on Linux x86_64 and
macOS arm64. It checks and builds the SDK and runs six in-memory test files:
`root_systems_wbtest.mbt`, `inventory_snapshot_wbtest.mbt`,
`system_memory_pagination_wbtest.mbt`, `system_processors_wbtest.mbt`,
`volume_drives_wbtest.mbt` and `chassis_sensors_wbtest.mbt`. It also exercises
the packaged SDK in separate consumer modules for both use cases:

- `python3 tools/test_packaged_inventory.py`: built-in inventory and one synthetic local file read by the archive CLI in text and JSON (including exact capacities above 2^53), plus DIMM continuation diagnostics and exact drive and volume capacity tests.
- `python3 tools/test_packaged_inventory.py --drive-diff`: drive membership regression and file-backed comparisons of subsystem drives and volume member/spare roles in text and JSON, plus failure-boundary checks.

向 `main` 或 `release/sdk-review-ci` 推送，或发起以其中任一分支为目标的拉取请求，均会
触发上述工作流。工作流在 Linux x86_64 和 macOS arm64 上检查并构建 SDK，运行系统发现、
清单快照、DIMM 分页、处理器、卷成员与热备盘、机箱传感器六份内存测试，再在独立的调用方
模块中验证本地打包的 SDK：
默认命令验证内置清单、命令行读取合成本地归档的文本和 JSON 输出、DIMM 续页诊断和磁盘、逻辑卷容量精确读取。`--drive-diff` 同时验证磁盘成员比对回归、
读取两个合成本地归档比对存储子系统磁盘和卷成员/专用热备角色，并验证错误边界。

For the node's paged CPU and DIMM collections, the packaged snapshot
asserts the full `Processors/cpu-unavailable` and `Memory/dimm-unavailable`
resource URIs with HTTP 404, plus the readable `cpu0` / `cpu2` and
`dimm0` / `dimm2` URIs in the advertised order. The second readable
resource in each collection is on its second page. Output retains CPU
core counts and DIMM capacity in MiB.

独立包快照断言 CPU、DIMM 各自分页，在一个成员 HTTP 404 时仍显示两页可读成员的完整 URI、
CPU 核数或 DIMM 容量（MiB），并分别打印两个失败成员的完整 URI 和状态。

The packaged snapshot asserts the rack chassis's `health=OK` and
`Health rollup=Warning`. Ordered sensor rows at their resource URIs show
`23.5 Cel`, `0 Cel`, `not reported Cel` and `null Cel`. The separate
`/redfish/v1/Chassis/rack/Sensors/temperature-unavailable` member produces
one HTTP 404 without hiding the readable sensors. The check is synthetic;
it does not verify a live chassis or vendor compatibility.

独立包快照断言同一机箱自身健康 OK 和汇总健康 Warning；温度依资源 URI 显示 23.5 Cel、
真实 0 Cel、未报告及 null。另一个温度成员的 HTTP 404 显示完整 URI，其余读数仍保留。
这是合成验证，不代表实机或厂商兼容验证。

The same snapshot keeps the RAID1 volume's members and dedicated spare
in separate rows with capacity and block size. Of its two synthetic RAID5
volumes, one reports `raid5-a-m1` HTTP 404 under member drives and the
other reports `raid5-b-s1` HTTP 404 under dedicated spare drives (both
with full URIs). The readable drives in both roles remain in advertised
order. This does not test real RAID hardware or rebuild behavior.

同一快照在 RAID1 中分别显示成员与专用热备的容量、块大小。两个 RAID5 分别模拟
成员与专用热备 HTTP 404，各按角色显示失败盘完整 URI，仍按原顺序保留其他盘。
不代表真实阵列硬件或重建行为验证。

The sections below describe additional local checks and historical results.
以下各节记录其他本地检查和历史结果。

## One local review / 一次本地验证

Use the toolchain and native dependencies documented in the README. Python 3 and
OpenSSL are required for synthetic TLS tests. No BMC account or network access to a
device is required. Registry downloads are needed on the first build.
使用 README 所列工具链与 native 依赖；合成 TLS 测试需要 Python 3 和 OpenSSL。
不需要 BMC 账户或设备访问权限，首次构建需要从 registry 下载依赖。

```sh
moon update
moon check --target native --deny-warn
moon test --target native --deny-warn
moon build --target native --release --deny-warn
moon run examples/offline --target native
python3 tools/test_mock.py
moon info --target native
moon fmt --check
moon package --list
```

The offline output is `demo: Synthetic server (power: On)`. The mock runner reports
HTTP/session/pagination/limits/TLS success, then authenticated-example cleanup and
redaction success. It fails with a nonzero exit code if an assertion fails. Certificates
and keys exist only in an automatically cleaned temporary directory.
离线输出为 `demo: Synthetic server (power: On)`。mock 脚本先报告协议检查成功，再报告
认证示例的退出及脱敏检查成功；任一断言失败都会返回非零退出码。测试证书和密钥仅存在于
自动清理的临时目录。

## Three end-to-end use scenarios / 三个端到端使用场景

These are reproducible library/application workflows, not three claims of protocol
coverage. Run commands from the repository root with the README's native toolchain
and dependencies installed. Use the current checkout: the scoped-session and aggregate
budget behavior below is Unreleased, not part of the published 0.1.0 baseline. No real
credentials or device address is needed. Scenarios 2 and 3 share one runner; run it once.

以下是可复现的库/应用流程，不把三个场景等同于协议全覆盖。安装 README 所列 native
工具链和依赖后，在仓库根目录运行。使用当前源码：下文的作用域会话和累计预算行为属于
Unreleased，而非已发布的 0.1.0。不需要真实凭据或设备地址；场景 2、3 共用同一脚本，
只需运行一次。

### 1. Build a read-only asset inventory / 只读资产盘点

**Goal:** discover a service and enumerate systems, chassis and management controllers,
retaining resource IDs and types for an inventory application. The independent DMTF
public rack-mount sample supplies the inputs. This check requires access to GitHub to
fetch seven hash-pinned files, then uses loopback HTTP only.

**目标：**发现服务并枚举系统、机箱和管理控制器，为资产应用保留资源标识与类型。
输入使用独立的 DMTF 公开机架服务器样例；需要访问 GitHub 下载 7 个固定哈希文件，
随后仅使用本机回环 HTTP。

```sh
python3 tools/test_reference.py
```

**Expected:** exit 0 and `pinned DMTF mockups: root and three inventory collections passed`,
followed by the pinned source commit and `7 hashes verified`. The executable asserts one
system (`437XR1138R2`), one chassis (`1U`) and one manager (`BMC`), with resource types
present. The runner verifies that all seven routes were read and no unexpected or
mutating request occurred. Missing or changed upstream data fails rather than falling
back to a synthetic success. See [the executable](../examples/reference/main.mbt) and
[provenance and limitations](REFERENCE.md). This is resource-shape evidence, not physical
hardware or authentication evidence.

**预期：**退出码为 0，输出上述成功行及固定源提交和 `7 hashes verified`。程序断言系统
`437XR1138R2`、机箱 `1U`、管理控制器 `BMC` 各一个且均有资源类型；脚本确认访问了
全部 7 个路由，没有意外请求或写请求。上游数据缺失或变更会失败，不会替换为自造成功
数据。此处证明资源格式与遍历，不证明物理设备或认证兼容。

### 2. Read a paged inventory without duplicate assets / 分页盘点并避免重复资产

**Goal:** a collector follows next-page links and obtains each unique resource once,
while rejecting cycles and stopping at explicit resource/time budgets instead of
returning a misleading partial inventory. The existing synthetic service has two Systems
pages: member 1 on the first page, members 1 and 2 on the second.

**目标：**采集器跟随下一页链接，每个唯一资源只返回一次；遇到循环或超出资源/时间预算
时明确失败，而不是返回容易被误认成完整清单的部分结果。现有合成服务的 Systems 第一页
包含成员 1，第二页包含成员 1 和 2。

```sh
python3 tools/test_mock.py
```

**Expected:** exit 0 and `mock integration: HTTP, session, pagination, limits, and TLS passed`.
The [integration executable](../examples/integration/main.mbt) asserts exactly two systems
with IDs `1` and `2`, rather than three entries. It also asserts `PaginationCycle`,
`PageLimit`, `MemberLimit`, `TotalResponseTooLarge` and `OperationTimeout` on the corresponding
fixtures. These assertions run automatically; no server needs to be started separately.
The runner requires Python 3 and OpenSSL and creates temporary local HTTP/HTTPS services.
Pagination is not a transactional snapshot: service-side changes can still cause omissions.

**预期：**退出码为 0，输出上述集成成功行。集成程序断言仅返回标识为 `1`、`2` 的两个
系统，而非三条记录；对应异常样例分别断言分页循环、页数、成员数、累计正文大小和操作
超时错误。无需另起服务器，脚本自动运行断言并创建临时 HTTP/HTTPS 服务；需要 Python 3
和 OpenSSL。分页不是事务快照，服务端并发变化仍可能造成遗漏。

### 3. Collect authenticated counts and close the session / 认证采集数量并关闭会话

**Goal:** a scheduled inventory application authenticates over verified HTTPS, reports
only aggregate counts, and attempts logout even when a read fails. Run the same
`python3 tools/test_mock.py` command once for both this scenario and scenario 2. It launches
the actual [session inventory example](../examples/session_inventory/main.mbt) with
synthetic environment credentials and a temporary trusted CA, first successfully and
then with an injected Systems HTTP 403 response.

**目标：**定时采集应用通过验证证书的 HTTPS 认证，只报告汇总数量，并在读取失败时也
尝试退出。与场景 2 共用上述脚本，一次运行即可。脚本以合成环境凭据和临时可信 CA 启动
实际认证清单示例，先验证成功路径，再注入 Systems HTTP 403 验证失败路径。

**Expected:** the runner finishes with `mock server: authenticated example, success/error cleanup, redaction and expected paths verified`.
It captures (rather than printing) the successful application's
`inventory: systems=2, chassis=1, managers=1`, then verifies a nonzero application exit
and HTTP 403 diagnostic on failure. It checks balanced login/logout counts across its
lifecycle cases and rejects output containing the synthetic password, token or private
response body. A passed runner exits 0 even though the deliberately failing child exits
nonzero. Temporary certificates and servers are cleaned up automatically.

**预期：**脚本最终输出上述认证示例成功行。成功应用的数量输出被脚本捕获而非直接打印；
失败应用须返回非零退出码且包含 HTTP 403 诊断。脚本检查其生命周期用例登录/退出数量
相等，并检查输出不含合成密码、令牌或私密响应正文。预期失败的子进程返回非零不影响
通过全部断言的脚本返回 0；临时证书和服务器会自动清理。

Session creation/deletion changes remote session state, though no device setting changes.
Cleanup has a deadline and can itself fail; this is not an unconditional guarantee that
an arbitrary BMC session is deleted. For authorized real use, the README documents the
HTTPS example and caller-managed credentials. Do not disable TLS verification, commit
credentials, or infer physical-device interoperability from these local fixtures.

创建/删除会话会改变远端会话状态，但不改变设备配置。清理有时限且本身可能失败，不能
保证任意 BMC 会话都一定删除。授权实机使用方式和调用方凭据管理见 README；不得关闭
TLS 验证或提交凭据，也不能从本地样例推断真实设备互通已经通过。

## Evidence map / 证据对应

| Claim / 声明 | Check / 检查 |
| --- | --- |
| Optional fields and strict JSON / 可选字段与严格 JSON | Unit tests and compiled README example / 单测与 README 编译示例 |
| Systems, Chassis, Managers / 三类资产清单 | Synthetic collections and resource GETs / 合成集合与资源读取 |
| Safe pagination / 安全分页 | Next links, duplicate suppression, cycles, page limits, unsafe URI rejection / 下一页、去重、循环、上限与危险 URI 拒绝 |
| Verified HTTPS / HTTPS 验证 | Untrusted certificate rejection, custom CA success, hostname mismatch rejection / 不可信证书拒绝、自定义 CA 成功、主机名不匹配拒绝 |
| Error diagnostics / 错误诊断 | Default status preserved; opt-in codes and MessageId with bounded fields / 默认状态保留，可选且字段受限的代码与 MessageId |
| Authentication lifecycle / 认证生命周期 | Login errors, discovery, token use, scoped cancellation cleanup, logout retry/expiry and lifecycle overlap rejection / 登录错误、发现、令牌、取消清理、退出重试/过期及并发拒绝 |
| Bounded requests / 有限请求 | Per-request and operation deadlines, per-response and total body limits, unique-member cap, no redirects / 请求及操作总时限、单次及累计正文限制、唯一成员上限、不跟随重定向 |
| Output minimization / 输出最小化 | Example prints counts; tests exclude synthetic passwords, tokens and private response bodies / 示例仅打印数量，测试排除合成密码、令牌与私密响应正文 |

The evidence map includes local checks beyond the automated SDK review above.
Inspect the workflow result for the exact commit and check any local-only cases
separately. `moon package --list` lists package contents without publishing.
此表也包含自动审阅之外的本地检查。请查看待审提交对应的工作流结果，另行验证仅在本地
运行的用例。`moon package --list` 仅列出包内容，不发布到 registry。

## Independent sample check / 独立样例检查

```sh
python3 tools/test_reference.py
```

This optional local check downloads seven pinned DMTF public mockups, verifies SHA-256,
and serves them only on loopback. The comparison below uses the same fixtures. See [REFERENCE.md](REFERENCE.md)
for provenance, copyright and the narrow interoperability claim.
本地可选步骤会下载 7 个固定的 DMTF 公开样例，校验 SHA-256，仅在回环服务上使用。
下方对照使用同一批样例。来源、版权与有限互通结论见上述说明。

## GoFish comparison / GoFish 对照

With Go 1.21+ installed, run `python3 tools/test_gofish.py`.
This checks the common read-only subset, not full feature parity. The runner verifies
each client's selected output against pinned inputs and explicit synthetic expectations;
it does not treat either client as the sole oracle. See [COMPARISON.md](COMPARISON.md).

安装 Go 1.21+ 后可在本地运行上述命令。仅验证共同的只读子集，不追求全量
功能对等。两个客户端的选定输出分别对照固定输入与明确的合成预期，不以任一客户端
作为唯一正确性标准，详细边界见对照说明。

## Boundaries / 边界

- No real BMC was used. Device interoperability requires a separately authorized test.
  未使用真实 BMC；设备互通需要另行授权验证。
- There are no device-mutating APIs. Session creation/deletion still changes remote state.
  不提供设备写操作 API，但创建/删除会话仍会改变远端状态。
- This is not GoFish/Swordfish feature parity, exhaustive schema coverage, or a performance benchmark.
  不代表 GoFish/Swordfish 功能对等、全 schema 覆盖或性能基准结论。
- Keep private operational records out of public examples.
  公开示例只使用合成数据。
- Published 0.1.0 and source changes under Unreleased are distinct. Only the maintainer
  publishes subsequent versions manually.
  已发布的 0.1.0 与 Unreleased 源码改动须区分；后续版本仅由维护者手动发布。

## Typed hardware extension / 类型化硬件扩展

The Unreleased [inventory guide](INVENTORY.md) lists exact fields, units and modern
resource boundaries. Run `moon run examples/hardware --target native` offline. Native
unit tests and `tools/test_mock.py` cover Missing/Null/Value, wrong types, unknown status,
linked collections, errors and shared limits. `tools/test_gofish.py` additionally checks
18 pinned DMTF files and a minimal synthetic modern graph through both typed clients.

具体字段、单位和现代资源边界见上述指南。离线硬件示例、原生单测和本机集成覆盖三态值、
错误类型、未知状态、链接集合、错误及共享限制；GoFish 对照另覆盖 18 个固定 DMTF 文件
与最小现代资源合成图。未进行真实 BMC 验证，也未发布 Mooncakes。

### Release check for network and PCIe inventory / 网络与 PCIe 清单发布前检查

Run these six suites inside a Linux guest with the pinned Go module and native
dependencies cached. Each suite serves synthetic resources on guest loopback
and checks the GET trace of both clients.

```sh
for suite in port_ethernet_links network_adapter_ports chassis_network_adapters chassis_pcie_devices pcie_device_functions system_pcie; do
  python3 -B "tools/test_${suite}.py" || exit 1
done
```

1. Follow a chassis through its network adapter and port to the advertised
   Ethernet interface. For each separately tested partial read, check the
   successful URIs in service order and the failure URI.
2. Read PCIe devices and their functions from their advertised collection or
   link array. Check a 404 between two successes, the initial URI for a page
   failure and the exact set of GETs. For a device advertising both function
   sources, check each reader's documented precedence. For each top-level system
   array, check duplicate occurrences and multiple failed URIs. Only members of
   the selected array should receive GETs, even when the system also links to
   its chassis or advertises the other array. The strict readers must still stop
   at the first missing member. [Source selection](INVENTORY.md)
3. Check the hardware measurements offline with the commands below. The native
   tests cover exact lane counts and integer clock speeds. The Go tests record
   its handling of fractional clock speeds. The recorded numeric differences and
   evidence needed for a nonstandard exception are in the [exception register](gofish/EXCEPTIONS.md).

```sh
moon test --frozen --target native --deny-warn pcie_test.mbt inventory_test.mbt memory_measurements_test.mbt inventory_fields_wbtest.mbt
(cd tools/gofish && GOPROXY=off go test -mod=readonly -count=1 -run '^Test(HardwareSpeedReadings|MemoryInventoryMeasurements)$' .)
python3 -B tools/test_drive_media_life.py
```

两条链路的通过条件包括成功项顺序、成员与分页错误的 URI 归属，以及只访问选定来源。
双来源 PCIe 功能按各入口各自的契约断言。数值回归覆盖内存、CPU、风扇、PCIe lane
与磁盘寿命。此项发布前检查覆盖上述硬件行为；整个库的验收步骤见页首。

## Extended inventory acceptance / 扩展清单验收

Run `moon run examples/extended --target native` for the offline count/presence example.
The existing native tests and mock runner additionally cover selected storage, network,
log, firmware and BIOS fields; missing/null/empty links; drive deduplication and
prevalidation; and shared byte, member, page and time limits. With Go installed,
`python3 tools/test_extended.py` checks both typed clients against 30 unchanged,
hash-pinned DMTF inputs and a separate 26-route synthetic graph.

运行上述扩展示例可查看离线的数量/存在状态输出。现有原生测试与 mock 另覆盖新增字段、
链接缺失/null/空值、磁盘去重与预校验，以及共享字节、成员、页数和时间限制。安装 Go 后
运行 `python3 tools/test_extended.py`，用 30 个固定哈希的未修改 DMTF 输入和独立的
26 路由合成图分别检查两个类型化客户端。具体选定字段及日志读取差异见 [COMPARISON.md](COMPARISON.md)。

The 2026-11-11 local macOS arm64 run passed all 31 native tests, the mock runner and
both GoFish comparison commands. These are selected-field results, not complete
GoFish parity or physical BMC validation; consult the exact commit's CI for remote
platform results. No Mooncakes publication is part of acceptance.

2026-11-11 本机 macOS arm64 验证通过全部 31 项原生测试、mock 及两项 GoFish 对照。
这只证明选定字段结果，不代表与 GoFish 完整对等或真实 BMC 验证；远端平台结果以具体
提交的 CI 为准。验收不包含 Mooncakes 发布。
