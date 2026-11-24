# AccountService collection navigation / 账户服务集合导航

Historical batch / 历史批次 17. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Selected repair / 本批修复

The eight remaining original account observations were navigation gaps, rather than missing
Accounts/Roles entry points. This batch repairs the two existing AccountService collection
methods using the direct typed collection functions implemented in batch 16. Certificate
navigation, root service singleton discovery and ManagerAccount.Role are separate call paths.

The fixed AccountService.UnmarshalJSON stores Accounts and Roles as Link, not ResolvedLink.
Link selects a nonempty @odata.id, otherwise href; collection content in the link object does
not replace a collection GET. Accounts/Roles return nil without a URI, otherwise delegate to
GetCollectionObjects. The MoonBit wrappers now make the same selected source/result choices,
reusing the existing Link helper and direct typed readers without a second mode or new walker.

原八项账户差异属于导航语义，Accounts/Roles 接口已存在。本批复用批次 16 直接集合读取，
修复两个入口。固定 GoFish 将两个字段保存为 Link：优先非空 @odata.id，否则 href；
链接中的内嵌集合内容不替代 GET。无 URI 返回 nil，有 URI 进入类型化集合读取。
服务根单链接、账户 Role 链接与证书导航分属其他调用链，不由本批自动闭合。

| Original observation / 原观测 | Previous moonredfish / 原行为 | Current selected behavior / 当前行为 |
| --- | --- | --- |
| roles_null | Field.Null projected as null | nil items, no collection request / nil 项目，不请求 |
| accounts_empty | Value([]) | nil items, one page GET / nil 项目，读取一页 |
| accounts_duplicates | First occurrence only, one member GET | Ordered duplicates and repeated GETs / 保留重复顺序和请求 |
| accounts_partial_failure | Raised HTTP error discarded successful array | Successful items plus failure keyed by denied URI / 成功项目与失败 URI 同时保留 |

These four original selected observations are repaired; this does not close the full error
object contract. The other four originals remain: service_inline_differs (request/value),
service_absent (presence), role_link_absent (presence), unsafe_role_link (path scope). None
was a missing public Accounts/Roles method. Original batch-09/10/11 reports are unchanged.

四项原选定观测已修复，不代表完整错误对象一致。其余四项分别是服务内联的请求/值、服务
缺失状态、Role 链接缺失状态与路径范围差异；历史观测不重写。

## API migration / API 迁移

Client::accounts(service) now returns TypedCollection[ManagerAccount], and
Client::roles(service) returns TypedCollection[Role], replacing Field[Array[T]]. Callers read
result.items and inspect result.failures even when items are present. Null items represent
Go nil, including missing/null/empty links and empty collections. Original JSON still retains
link presence. This is a source-level return-type change in the unreleased checkout, not an
update to the installed Mooncakes 0.1.0 package. The generated interface and compile-only
example show the new API. There is no parallel strict/compat contract.

两个方法返回类型从 Field[Array[T]] 改为 TypedCollection[T]。调用方改读 `.items`，并在
有成功项目时仍检查 `.failures`；Null 对应 Go nil，链接原始存在性仍在 JSON 中。这是
未发布源码的返回类型迁移，已安装的 Mooncakes 0.1.0 不受此本地提交替换。

The existing typed walker preserves order, duplicate members, inline members with Id,
pagination and partial results. Page failures use the initial collection URI; member failures
use the member URI. Its native member resolution remains sequential under existing budgets,
while Go schedules members concurrently. The shared Link helper was only renamed from
key_collection_link to collection_link; Key behavior and its public API did not change.

复用分页器保留顺序、重复、Id 内联、分页和部分结果；页错误归初始集合 URI，成员错误归
成员 URI。现有限额和串行/并发差异继续。Key 链接助手仅内部改名，公开 API 与行为不变。
