# Service singleton lifecycle / 服务单链接生命周期

Historical batch / 历史批次 18. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented call group / 实际调用组

| Fixed GoFish method | Existing MoonBit entry |
| --- | --- |
| Service.AccountService | Client::account_service(root) |
| Service.CertificateService | Client::certificate_service(root) |
| CertificateService.CertificateLocations | Client::certificate_locations(service) |

All three fixed methods call ResolveOrGet on ResolvedLink. The new private service helper
has those three actual callers and reuses the existing bounded GET. It handles the normal
inline-versus-fetch decision and consumes the retained inline opportunity once per owner
field, as the fixed reference does. It does not replace the other linked_resource readers
or implement the complete public Go ResolveLink/ResolvedLink/ResolveOrGet APIs.

The selected rules are:

- Missing/null/empty links return nil without a GET.
- ResolvedLink uses @odata.id when it is a string, including an empty string; href is used
  only when @odata.id is not a string. This differs from collection Link's nonempty fallback.
- A bare URI or a decorated object without a populated Id is fetched. Metadata such as
  @odata.type or Name alone does not make it a complete inline resource.
- A populated inline Id is returned on the first call without a GET. A later call on the
  same owner uses its URI, returning nil if no URI exists. Inline href-only objects keep an
  empty entity @odata.id; the href is used for the later fetch.
- Resource keeps private per-owner consumption state. Copies share it; a fresh GET or
  parse_resource creates independent state. JSON and reported links are not rewritten.

三个固定方法都使用 ResolvedLink／ResolveOrGet。本批助手仅接通三个实际调用方，复用
既有有界 GET，其他导航不变，也不将此助手映射为完整 Go 通用 API。无链接返回 nil；
字符串 @odata.id 即使为空也优先，只有不是字符串时才用 href，这与集合 Link 不同。
仅有装饰元数据或 Name 不算完整内联；带 Id 的内联首次返回，后续调用按 URI GET，
无 URI 则 nil。Resource 的私有消费状态随副本共享，重新解析/GET 独立，原 JSON 不改。

## Public contract and repairs / 公开契约与修复

Return signatures remain Field[Resource], with Value for a resource and Null for Go nil.
These three navigations now collapse missing/null/unset links into Null; callers that used
Missing to detect an unadvertised service must inspect owner.json for original presence.
The generic Resource view remains available for downstream Accounts/Roles, certificate
locations and collection readers. Resource now has private consumption state in its generated
interface; resources are obtained through GET/parse_resource, and copies share that lifecycle.
The doc example compiles the unchanged three signatures. No strict/compat mode is added.

返回类型仍为 Field[Resource]，Value 表示资源，Null 对应 Go nil。三个入口现在将缺失、
null 和未设置链接归为 Null；原来依赖 Missing 判断声明存在性的调用方应检查 owner.json。
Resource 仍是通用读取视图，接口中新增私有消费状态；通过 GET/parse_resource 获取资源，
副本共享生命周期。仓内投影与说明同步更新，没有新增两套模式。

| Prior selected observation / 原观测 | Before / 原行为 | Current / 当前 |
| --- | --- | --- |
| account/service_inline_differs | GET linked service | First call returns inline account service / 首次内联 |
| account/service_absent | Missing | Null / Go nil, no GET |
| certificate/service_inline_differs | GET linked service | First call returns inline certificate service / 首次内联 |
| certificate/locations_inline_differs | GET linked locations | First call returns inline locations / 首次内联 |
| certificate/service_absent | Missing | Null / Go nil, no GET |
| certificate/locations_null | Already Field.Null, projected as null | Explicit nil contract/projection / 统一 nil 契约及投影 |

Six prior selected observations now agree: two account and four certificate. Five involve
library request/value behavior; locations_null already returned Field.Null and only its
nil interpretation/projection changed. It is not counted as a newly implemented read method.
The two remaining original account cases are role_link_absent (presence) and unsafe_role_link
(path scope). Six certificate navigation cases remain: located_duplicates, database_absent,
boot_null, subjects_empty, database_denied_member and subjects_invalid_later_path. Their
duplicate/nil/partial-result/prevalidation semantics are not repaired by singleton discovery.

两项账户、四项证书选定观测现相同；五项涉及库的请求/值行为，locations_null 原本已返回
Field.Null，只统一 nil 解释及投影，不算新增读取方法。账户剩 Role 链接缺失与路径两项，
证书剩六项集合/链接数组行为，均不由服务发现自动关闭。
