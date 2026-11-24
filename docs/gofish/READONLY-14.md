# Account Key collection reads / 账户 Key 集合读取

Historical batch / 历史批次 14. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented call chain / 实际调用链

`client.account_keys(account.resource)` now follows ManagerAccount.Keys and delegates to
`client.list_referenced_keys(uri)`. Both return KeyCollection, with `items : Field[Array[Key]]`
and `failures : Map[String, Error]`. Successful items and failures can coexist; callers must
inspect both. Null represents Go's nil slice, including a collection with no successful items.
No Missing result is produced. There is no new global mode or generic collection framework.

新增账户 Keys → list_referenced_keys → 已有 Key 解析链。结果同时携带成功项目与逐 URI 错误，
调用方须检查两者；无成功项目时为 Go nil 对应的 Null，不返回 Missing。

| Pinned GoFish API | Native API / 本库 API |
| --- | --- |
| ManagerAccount.Keys | Client::account_keys(Resource) |
| ListReferencedKeys | Client::list_referenced_keys(String) |
| Returned slice plus CollectionError.Failures | KeyCollection.items plus failures |

The account is already fetched. Its explicit Keys link prefers nonempty @odata.id, then href;
an absent/null/empty link returns nil without a GET. An inline-looking Keys advertisement still
fetches its link, as GoFish's ManagerAccount decoder stores a Link here. No path is guessed.

账户已读取后，Keys 链接优先使用非空 @odata.id，再使用 href；缺失/null/空链接不发 GET。
Keys 注解即使附带 Members，仍按 GoFish 的 Link 关系读取广告 URI，不推测路径。

Collection pages are gathered before resolving linked members. Missing/null/empty Members
produce nil. Null members and objects with neither Id nor @odata.id are skipped. A nonempty
Id marks an inline Key; it is parsed without another GET, including an inline Key without a
URI. A link decorated only with @odata.type is fetched. Source order and duplicate members
are retained, including across continuation pages. All selected Key data uses the existing
batch-13 parser without changing its properties or defaults.

先收集分页再解析链接成员。缺失/null/空 Members 返回 nil；null 成员及同时缺少 Id/URI 的
对象跳过。非空 Id 的内联 Key 不再 GET，允许其没有 URI；仅有类型注解的链接仍读取。
跨页保留顺序和重复项，复用批次 13 的 Key 属性与默认值。

Later-page errors retain earlier pages, and member errors retain other successful members.
Page/continuation failures use the initial collection URI as the failure-map key, matching
GetCollectionObjects; member failures use their URI. A malformed Key member invalidates its
whole page before any member of that page is accepted. Inline Keys reporting nonempty
@Message.ExtendedInfo are rejected while other items remain available. Full typed error data
is still unmapped; the native representation here is InvalidResponse.

后续页错误保留前页，成员错误保留其他成功项目。分页错误记在初始集合 URI，成员错误记在
成员 URI。畸形 Key 成员使整页不被接收；内联扩展错误信息使该成员失败而保留其他成员。
完整类型化错误数据仍未映射，此处本库使用 InvalidResponse。

## Direct observations / 实际观测

Each host ran 19 actual native/GoFish cases: seven account-link cases, a direct empty link,
three empty/missing/null collection shapes, mixed inline/null/decorated/duplicate members,
opaque-query pagination, member failures, a later-page failure, a pagination loop, collection
403, a malformed page and inline extended-error information. All selected item projections,
nil states, order/duplicates and failure URI sets agree. Fifteen complete selected observations
agree; four retain different error representations:

两平台各运行 19 个实际双客户端场景，覆盖账户链接、空集合、混合成员、带不透明查询的分页
及部分失败。选定项目投影、nil、顺序/重复和失败 URI 集合相同；15 项完整选定观测相同，
以下 4 项保留错误表示差异：

| Input | Native / 本库 | GoFish 0.27.0 |
| --- | --- | --- |
| member_failure, malformed fetched Key | InvalidResponse | json.UnmarshalTypeError |
| pagination_loop | PaginationCycle | error("collection pagination loop") |
| malformed_page | InvalidResponse | json.UnmarshalTypeError |
| inline_error | InvalidResponse | schemas.Error with extended information |

The fixture asserts each case's exact account/page request prefix and complete GET multiset,
including duplicate GET counts. GoFish resolves members concurrently; native resolution is
sequential, so member arrival order is not asserted equal. Actual sequences are retained in
each report. Additional paths or non-GET requests fail. No key host, action or unused href
is followed. These observations do not establish full API or scheduling equivalence.

夹具检查每项账户/分页的有序前缀及完整 GET 多重集（含重复次数）。GoFish 并发读取成员，
本库串行，因此不把成员请求到达顺序认作一致；两份轨迹均原样保留。额外路径或非 GET
均失败；不跟随密钥主机、动作或未选中的 href。这不代表完整 API 或调度一致。
