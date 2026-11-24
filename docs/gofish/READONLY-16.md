# Direct typed collections / 直接类型化集合

Historical batch / 历史批次 16. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented interfaces / 实际接口

The matrix had three unmapped direct collection functions, although owner navigation and
selected resource decoders already existed. This batch adds those direct entry points as one
usable group. They require an explicit collection URI, reuse Resource::manager_account,
Resource::role and Resource::certificate, and never enumerate accounts by scanning a service.

| Fixed GoFish function | MoonBit API |
| --- | --- |
| ListReferencedManagerAccounts | Client::list_referenced_manager_accounts |
| ListReferencedRoles | Client::list_referenced_roles |
| ListReferencedCertificates | Client::list_referenced_certificates |

All return TypedCollection[T], containing items : Field[Array[T]] and failures : Map[String,
Error]. Null items represent Go nil, including empty URI/collection results. Successful items
and per-URI failures coexist. This result shape expresses Go's slice-plus-CollectionError in
MoonBit without losing partial results; it is not the full Go CollectionError API.

三项原为 U 的直接集合入口现接通，复用已有三类解析器；返回 TypedCollection[T]，同时包含
成功项目及逐 URI 错误，nil 用 Null 表示。需明确传入集合 URI，不扫描真实服务，不改变账户、
权限、证书或密钥。结果类型仅表达读取结果，不等同于完整 Go 错误 API。

The private walker has three actual callers. It reads all pages before resolving members,
retains service order and duplicates, skips null/anonymous empty members, uses inline members
with Id even without @odata.id, and fetches link-only members individually. A malformed
selected member rejects its whole page; previously decoded pages survive later page failures.
Page failures use the initial collection URI. Inline extended error information and member
failures are retained by URI. Existing body/total/page/member/time budgets still apply.
Native member resolution remains sequential while Go schedules it concurrently.

私有分页读取器服务三个实际入口，先收集分页，再按服务顺序解析成员，保留重复、内联和部分
成功；页内选定解码错误使该整页失败，前页仍保留。分页错误归初始 URI，成员错误归成员 URI。
沿用现有限额；本库串行、Go 并发调度的差异继续保留。

Existing accounts, roles, certificates, boot_certificates, account_role, certificate service/
locations/subjects and Key APIs are unchanged. In particular the eight prior account and ten
certificate navigation differences remain; adding a direct entry does not close them. The
existing Field and owner-navigation APIs have their separate behavior documented in earlier
batches. No full-family or V equivalence is claimed.

旧导航和 Key API 未改；账户八项、证书十项导航差异不会因新增直接入口自动关闭。完整基础、
原字节、错误、Status、未选字段/动作/链接解码、调度、路径/限额以及旧 ActionInfo/Key 差异均保留。

## Actual cases / 实际场景

tools/test_typed_collections.mbtx executes 11 shapes for each of the three typed decoders:
empty URI, empty/missing/null Members, ordered inline/defaulted/duplicate members, opaque
continuation, member failures, later-page HTTP failure, malformed page, inline reported error
and pagination loop. Full/null resource bodies and fixed Go selected projections come from
the unchanged batch-15 Mac report. Both clients execute the new collection calls; the older
report supplies fixture inputs and expectations only. Certificate projection includes SlotId.

两客户端各实际运行三类资源的 11 种集合形态，共 33 项。复用旧报告的正常/空值输入和选定
Go 预期，实际结果来自本批调用；证书投影包含 SPDM 槽位，成功成员完整选定字段都参与比较。

Each host records **21 same selected observations and 12 error-representation differences**.
Items, ordering/duplicates and failure URI sets agree in every case. For each family the four
retained error differences are member malformed fields, whole-page malformed fields, inline
extended error and pagination cycle. They project InvalidResponse versus json_type/redfish,
or PaginationCycle versus a Go errors.New message. Equal HTTP projections are selected
observations, not evidence that complete error objects are identical.

每平台 21 项选定同观测、12 项错误表示差异。成功项目、顺序/重复和失败 URI 均相同；四类
错误表示差异在三族各自保留，HTTP 投影相同也不代表完整错误对象已对齐。

The harness asserts startup, per-case page prefixes and complete GET multisets including
duplicate counts. Exact member arrival order is not asserted across concurrent Go requests.
Actual sequences are saved; unexpected paths and any non-GET request fail the run. Advertised
actions/hosts are synthetic and never followed. No credentials, key/certificate operations,
account mutation, SPDM protocol operation or real-device request is involved.

夹具断言启动、分页前缀及完整 GET 多重集，保存实际顺序；不把 Go 并发到达顺序视作一致。
额外路径或非 GET 均使对照失败。仅合成 loopback，无凭据读取、写动作或实机操作。
