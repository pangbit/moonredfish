# VirtualMedia collections and owner navigation / 虚拟介质集合与拥有者导航

Historical batch / 历史批次 22. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Reference and implementation / 参考与实现

The pinned [ListReferencedVirtualMedias][media], [ComputerSystem.VirtualMedia][system],
[Manager.VirtualMedia][manager] and [VirtualMedia.ClientCertificates][media-certs] all
reach GetCollectionObjects. Owner methods guard empty decoded Links to nil first.
[Link][links] selects nonempty @odata.id, falling back to href. The existing native
owner entry points instead used linked_members, deduplicated fetched members and lost
partial successes on error; the direct VirtualMedia collection entry was missing.

This batch connects those entry points to the already reviewed read_typed_collection
implementation, using the existing selected VirtualMedia/Certificate parsers. The shared
reader and transport are unchanged. Pages are gathered before member resolution;
service order and duplicates survive, Id-bearing inline members avoid GET, and successful
items coexist with per-URI failures. Empty links/collections use nil items. Native member
resolution remains sequential, whereas Go resolves concurrently and restores input order.
This is selected collection/result coverage, not complete model or scheduling equivalence.

固定源码的四个入口均进入同一集合读取流程；拥有者方法先对空 Link 返回 nil，Link 优先
非空 @odata.id，再用 href。旧原生拥有者入口会去重并在失败时丢失部分成功，且缺直接集合
入口。本批复用已审的类型化集合读取器与选定解析器，补齐正常读取链；保留页/结果顺序、
重复项、内联对象和成功项/逐 URI 失败。原生仍串行，Go 并发后恢复输入顺序，调度不称一致。

## Public contract and migration / 公开契约与迁移

| GoFish API / 参考接口 | MoonBit entry / 入口 | Result / 结果 |
| --- | --- | --- |
| ListReferencedVirtualMedias | Client::list_referenced_virtual_media(uri), new | TypedCollection[VirtualMedia] |
| ComputerSystem.VirtualMedia, Manager.VirtualMedia | Client::virtual_media(owner), migrated | TypedCollection[VirtualMedia] |
| VirtualMedia.ClientCertificates | Client::virtual_media_client_certificates(media), migrated | TypedCollection[Certificate] |
| VirtualMedia.Certificates | Client::certificates(media), existing reader reused | TypedCollection[Certificate] |

The two migrated unreleased methods previously returned Field[Array[T]]. Callers now read
result.items and result.failures. Null items mean nil (including no link or an empty result);
Value(items) preserves order and duplicates. .failures maps the failed member URI to its
error; collection/page errors use the initial collection URI. A failed later page preserves
earlier pages, and a failed member preserves other successful items. Inspect both fields.
Raw owner JSON remains available for original missing/null/Link presence. Both old in-repo
call sites in examples/compare/virtual_media.mbt migrate; the new comparison observes complete
selected items plus the failure map. Existing server Certificates navigation retains its type.

两个未发布方法原为 Field[Array[T]]，现改读 result.items/result.failures。Null 表示 nil，
包括无链接或空结果；Value 保留顺序与重复。成员失败按其 URI 记录，集合/页失败按初始集合
URI 记录；后页失败保留前页，成员失败保留其他成功项。调用方须同时检查两字段，原始
存在性查 owner.json。仓内两个旧调用均迁移，服务器 Certificates 入口返回类型保持。

The sources stay separate: System/Manager use their top-level VirtualMedia Link only;
client and server certificates use ClientCertificates and Certificates respectively.
Neither nested Links.VirtualMedia nor another certificate collection supplies a fallback.
Image/action/ActionInfo URLs remain data. No insert/eject, download, certificate/key or
authenticated/cross-origin operation is added. Existing URI, response/page/member/operation
budgets and redirect restrictions apply unchanged. Errors in unselected owner/model fields
can still differ from Go's whole-object validation.

来源严格按原接口选择，不从嵌套 Links 或另一证书集合回退；Image/动作/ActionInfo 仍仅作数据。
既有路径、限额、重定向与认证安全边界保持。完整拥有者/模型校验及错误表示仍有缺口。

## Targeted comparison and repaired observations / 定向对照与观测修复

`moon run tools/test_virtual_media_navigation.mbtx <report.json>` executes actual pinned
GoFish public calls and native public calls against a fresh loopback server. There are
**41 cases per host**: eight direct collections, ten System, ten Manager, ten client
certificate and three existing server-certificate reuse cases. Shapes include nil links,
href/empty-id fallback, empty/null members, opaque-query continuation pages, ordered duplicate
and inline members, member HTTP failure, later-page HTTP failure and denied collections.
The three server cases cover no link, pagination and a failed member while the client source
is a decoy. All selected results, including per-URI HTTP failure maps, agree.

Every request must be a known GET. Owner/page prefixes and native member order are checked
exactly; Go member multiplicities are checked while its actual concurrent request order is
saved. No decoy image/action/ActionInfo/other collection request is allowed. This does not
test concurrent native calls, query-option APIs or alternative path namespaces.

`moon run tools/test_virtual_media_reads.mbtx <report.json>` preserves all thirty historical
batch-07 logical inputs and eight batch-21 typed GET cases. Current results are **38 cases:
30 same selected observations / 5 both reject / 3 known differences**, on both hosts.
The six newly repaired observations are system_absent, manager_null,
client_certificates_absent, manager_empty, media_duplicates and media_partial_failure.
They now agree on nil, repeated member GETs/order and retained partial items. The original
thirty-case subset is 22/5/3; the eight additional typed GET cases still agree.

The three retained cases are unselected_password_wrong_type,
unselected_action_info_wrong_type and unsafe_client_collection. For the last, native returns
nil items with a collection failure and performs no GET to /outside; Go fetches it and
returns its client certificate. The legacy regression projection observes only the aggregate
collection error/items; the new navigation comparison separately observes per-URI failures.
The five both-reject cases still have InvalidResponse versus Go JSON error representations.

双平台各 41 项正常集合/拥有者对照，选定结果及 HTTP 逐 URI 失败相同；请求轨迹保存，
原生顺序与页前缀精确检查，Go 成员请求仅比较次数并记录实际顺序。旧 38 项回归为
30/5/3，关闭上述六项导航观测；两项未选字段与 /outside 路径差异、五项错误表示保留。
unsafe_client_collection 现在返回集合失败/nil 项，仍拒绝越界请求，不能据此称路径一致。

[media]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/virtualmedia.go#L273
[media-certs]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/virtualmedia.go#L369
[system]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/computersystem.go#L1565
[manager]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manager.go#L922
[links]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/types.go#L21
