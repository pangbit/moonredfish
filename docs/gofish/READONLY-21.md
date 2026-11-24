# Typed VirtualMedia reads and URI investigation / 类型化虚拟介质读取与 URI 核查

Historical batch / 历史批次 21. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## URI causes and pending contracts / URI 原因与待决契约

This investigation reads the actual pinned implementation, rather than treating similar
navigation names as identical. These are source-derived findings, not new same-input runtime
results. Existing runtime differences retain their original reports. No URI, redirect,
authentication or credential policy is changed in this batch.

| Input / 输入 | Fixed GoFish source behavior / 固定源码行为 | Current native behavior and next work / 当前行为及后续 |
| --- | --- | --- |
| Missing ManagerAccount.Links.Role (`role_link_absent`) | Link becomes empty; Role() checks empty and returns nil without GET (manageraccount.go:361) | Native still returns Missing. This safe nil/Link-selection repair remains independent, unimplemented here / 缺失返回值仍不同，可独立修复 |
| Role URI `/outside` (`unsafe_role_link`) | Nonempty URI reaches GetObject; default BuildQuery leaves it unchanged, client concatenates configured endpoint and `/outside` | Native rejects outside `/redfish/v1` before GET. Requires an explicit decision on allowed same-host namespace / 允许路径范围待明确裁决 |
| Certificate Subjects `[C0,/outside]` | GetObjects fetches both and preserves their input order | Native retains C0 with `/outside` InvalidPath; this remains a path difference / 保留合法项不等于路径闭合 |
| Certificate link-array element with empty URI | GetObjects has no per-URI empty guard. GetObject calls BuildQuery; with no added query options, APIClient.GetWithHeaders substitutes `/redfish/v1/` for empty URI | Native rejects empty URI. The pinned default path requests ServiceRoot; it is not an empty/nil-pointer result. Default-root handling remains unimplemented and must not be marked equivalent / 空 URI 实际回退根资源，仍未实现 |

Relevant fixed source: [Role and Links decoding][account], [Link/Links][links],
[GetObject/GetObjects][entity], [BuildQuery][query] and [GetWithHeaders/request creation][client].
The client path concatenation and auth-header construction do not establish arbitrary
cross-origin/redirect credential behavior. No authenticated or cross-origin probe ran.
Native absolute-URI/path/redirect restrictions remain. For `/outside`, record a policy
decision before broadening the namespace; do not label it a confirmed GoFish defect.
Empty URI needs a distinct default-root contract, not an inferred nil-object exception.

已按固定源码区分普通 Role 的空链接早退、GetObjects 的逐 URI 读取和 HTTP 客户端的空 URI
根路径回退。尤其空证书 URI 不能继续被假定为 nil 指针；无附加查询选项时会请求 ServiceRoot。
本批不把源码推导冒充新运行对照。两项账户、证书越界与空 URI 差异均保留；路径放宽待明确
策略决定，不推断跨站凭据或重定向行为，不将任何项认作已获准 GoFish 缺陷例外。

To continue useful normal reads without that policy decision, this batch selects the missing
typed VirtualMedia GET/parser chain. It follows the existing advertised URI and reuses the
current transport and Go-default helpers. No global mode or extra transport framework is added.

为继续正常读取而不阻塞于路径策略，本批补齐缺少的类型化 VirtualMedia GET/解析链；复用
现有 URI 读取、限额和默认值助手，不新增全局模式或传输框架。

## Implemented read chain and migration / 实际读取链与迁移

`Client::get_virtual_media(uri) -> VirtualMedia` performs one existing bounded GET, then calls
`Resource::virtual_media()`. An already fetched Resource still parses without another GET.
The new public entry maps GetVirtualMedia as a candidate, not complete model/API parity.
The existing view retains nine reported strings, three boolean fields, MediaTypes, selected
Status, and two action-advertisement flags. Unknown enum/string values remain strings.

| Field group / 字段组 | Current selected contract / 当前选定契约 |
| --- | --- |
| Nine string fields | Missing/null become Value(""); present strings unchanged / 缺失或 null 为 Go 空字符串 |
| VerifyCertificate | Missing/null become Value(false); it remains a reported service value / 缺失或 null 为 false |
| Inserted, WriteProtected | Missing/null become Null (Go nil pointer); explicit false remains Value(false) / nil 与 false 区分 |
| MediaTypes | Missing/null become Null; empty stays Value([]); null elements become ""; order/duplicates/unknown strings retained / nil、空数组、顺序重复保留 |
| Selected Status | Missing/null become Value of a zero struct; State/Health/HealthRollup use empty-string defaults / 选定结构字段按 Go 零值 |
| SupportsMediaInsert/Eject | Still derived only from nonempty action targets; same-named top-level booleans ignored / 原动作声明推导逻辑保留 |

Public field types and Resource::virtual_media's signature are unchanged, but their presence
semantics migrate from the old Field contract above. Callers requiring original missing/null
information inspect media.resource.json. No caller should use VerifyCertificate to configure
its own TLS or infer that advertised actions are authorized. Image, UserName and action URLs
remain returned data. This adds no password accessor, image access, action invocation or trust
operation. Full Entity/Status/raw-byte/error APIs and unselected Password/ActionInfo validation
remain gaps. Certificate collections retain their separate existing contracts.

新增单资源类型化 GET，复用原解析器。字段类型不变，但缺失/null 从三态迁移为上述 Go 零值、
可空指针及列表语义；需原始存在性时读取 resource.json。适配器同步迁移可空布尔和 nil 列表
投影；原动作标志逻辑保留。Image/用户名/动作 URI 仅为数据，无密码访问器、映像访问或控制。
完整 Entity/Status/原字节/错误 API 和未选字段校验仍未完成。

## Direct comparison and affected observations / 直接对照与受影响观测

`tools/test_virtual_media_reads.mbtx` supersedes the historical Python harness for current CI.
The Python source remains unchanged as historical fixture provenance; its old expectations
are not the current command. The new runner preserves all thirty parsed batch-07 case inputs
and their original navigation shapes. It reconstructs synthetic supporting objects and
records new exact wire bodies; this is not a claim that old serialized byte streams were saved.

Eight additional direct cases cover an opaque query (`?view=full&opaque=a%2Fb`), explicit false
pointers, mixed null/unknown/duplicate media types, empty Status, null selected Status members,
image/action-info decoys and HTTP 403/404. All media cases invoke the actual typed getter in
both adapters. Every GET is checked against the per-case trace; no image/action/ActionInfo
request is allowed. Query bytes remain unchanged in the observed request target. Go collection
member multiplicities are checked while actual concurrent order is recorded; scheduling parity
is not claimed. Each native request sequence keeps owner/page reads first.

Both hosts yield **38 cases: 24 same selected observations / 5 both reject / 9 known differences**.
The four repaired old model cases are media_missing, media_null, image_null and
media_types_null_member. The old thirty-case subset now yields 16/5/9; the eight new cases
agree. Both-reject cases still have InvalidResponse versus Go JSON error representations.

The nine retained cases are unselected_password_wrong_type, unselected_action_info_wrong_type,
system_absent, manager_null, client_certificates_absent, manager_empty, media_duplicates,
media_partial_failure and unsafe_client_collection. None is removed, waived or mapped as
complete. The independent account/certificate URI differences above are not rerun or repaired.

当前 CI 改用 .mbtx；旧 Python 与正式 JSON 不改，保留为历史来源。复用全部 30 个解析后输入，
支持对象重新构造并记录本次正文，不追认历史字节身份。新增 8 个正常 GET/HTTP 场景，合计
38 项为 24/5/9；关闭四项旧模型观测，九项未选字段/集合/路径差异及五项错误表示差异保留。
query 请求目标原样保留，不访问 Image/动作/ActionInfo，不称并发一致；账户/证书 URI 项未重跑。

[account]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manageraccount.go#L361
[links]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/types.go#L21
[entity]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/entity.go#L470
[query]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/odata.go#L80
[client]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/client.go#L411
