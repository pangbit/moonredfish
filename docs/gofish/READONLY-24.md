# AccountService policy reads / 账户服务策略读取

Historical batch / 历史批次 24. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Selection and implementation / 选择依据与实现

The fixed [AccountService][service] source exposes ordinary authentication capability,
restriction and guidance fields, while the prior native AccountService navigation returned
only a generic Resource. This batch adds a usable selected AccountService view and direct
typed GET, reusing model_string/model_bool/model_strings, Health and existing collection
navigation. It does not implement all AccountService fields or its UnmarshalJSON API.

| GoFish field / 参考字段 | MoonBit / 字段 | Selected contract / 选定契约 |
| --- | --- | --- |
| HTTPBasicAuth | http_basic_auth | Open string, absent/null → Value("") |
| LocalAccountAuth | local_account_auth | Open string, absent/null → Value("") |
| ServiceEnabled | service_enabled | Bool, absent/null → Value(false) |
| RequireChangePasswordAction | require_change_password_action | Bool, absent/null → Value(false) |
| PasswordGuidanceMessage | password_guidance_message | String, absent/null → Value("") |
| PasswordGuidanceMessageID (`PasswordGuidanceMessageId`) | password_guidance_message_id | Exact wire tag, Go string default |
| RestrictedOemPrivileges | restricted_oem_privileges | Nil/empty/order/duplicate/null-member string slice |
| RestrictedPrivileges | restricted_privileges | Same; unknown privilege strings retained |
| SupportedAccountTypes | supported_account_types | Same; unknown account types retained |
| SupportedOEMAccountTypes | supported_oem_account_types | Same |
| Status | status : Health | Only State, Health and HealthRollup; zero-struct/string defaults |

The [reference unmarshal][decode] does not assign HTTPBasicAuth="Enabled" for an absent
field, although its comment describes that policy default. Actual GetAccountService gives
the Go zero string for absent/null; native keeps that same observed value. No authentication
fallback, effective permission, health classification or disabled-service behavior is inferred.
This is not a DMTF defect exception. Enum aliases/constants, complete Status.Conditions and
full Entity/RawData byte semantics remain unmapped. Original presence/unselected values remain
in view.resource.json, and the selected Status object is retained in view.status.json.

选取认证能力、权限限制与密码指引的正常只读字段，新增 AccountService 视图和类型化 GET，
复用已有标量/列表/Health 解码与集合导航。缺失/null 按 Go 零值，列表保留 nil/空、顺序、重复
及 null 成员转空字符串。HTTPBasicAuth 注释写 Enabled，但固定实现实际缺失/null 为 ""；本批
按实际 GoFish 对齐，不推导认证策略，不认定官方例外。Status 仅三个字符串，非完整模型。

## Public calls and limits / 公开调用与限额

`resource.account_service()` decodes an already fetched Resource without a request.
`client.get_account_service(uri)` performs one GET through read_resource with the existing
ReadBudget and @async.with_timeout/OperationTimeout wrapper. Both total response bytes and
operation deadline apply, in addition to existing per-request limits and URI/auth checks.
It does not replace the transport or weaken path, TLS, redirect or credential boundaries.
The operation budget covers this single call. Later accounts/roles calls retain their own
existing budgets; the whole multi-call application workflow is not one shared budget.

The existing `client.account_service(root) -> Field[Resource]`, `accounts(service)` and
`roles(service)` signatures/behavior are unchanged. Decode an existing navigation result
with Resource::account_service, or call the new direct getter; then pass view.resource to
the existing Accounts/Roles methods. No in-repository caller migration is required. The
compiled API example exercises this public shape. Reading the view performs no account
creation/update, password action, privilege change or external-provider request. No secret
field is added or read by this group. Existing SNMP secret evidence remains absent/null only.

资源转换无请求；直接 GET 使用原 ReadBudget/操作期限包装，路径、TLS、认证和单请求限制保留。
旧 account_service(root) 仍返回 Field[Resource]，accounts/roles 仍接 Resource；新视图通过
.resource 接通已有导航，无旧调用迁移。每次调用各自受预算约束，不声称跨整条工作流共享。
读取不应用账户设置、不改变权限或认证、不请求外部提供者，也不新增秘密字段。

## Actual comparisons and checks / 实际对照与检查

`moon run tools/test_account_service.mbtx <report.json>` invokes the real native APIs and
fixed GoFish [GetAccountService][get]/Accounts/Roles on fresh synthetic loopback servers.
Both hosts have **18 cases: 13 same selected observations / 4 both reject / 1 retained path**.

- Ten normal/default cases cover absent/null fields, nil/empty/null-member lists,
  contradictory reported policy values, duplicate privileges, unknown strings, Unicode
  guidance, unselected raw fields and absent/null/empty/selected Status values.
- Four wrong selected types are rejected by both; native InvalidResponse and Go json_type
  remain distinct error representations, not four complete equivalence claims.
- One HTTP 403 is the same selected HTTP category. `/outside` is still refused natively
  without a GET and requested by Go on the same loopback origin; that policy remains open.
- Two complete usable chains read the typed service then reuse Accounts/Roles collections.
  Inline members, two pages, duplicate fetched members and a denied member retain order,
  successful items and per-URI failures. Native member order is exact; Go member counts are
  checked and its actual concurrent request order saved. No scheduling equivalence claim.

Both hosts pass native check and **19 affected tests**: the prior 13 account/Role/SNMP tests
and examples plus six AccountService checks (three model tests, two budget tests, one compiled
public API example). The new GET rejects an over-64-byte body with TotalResponseTooLarge
and a 300 ms response under a 50 ms operation deadline with OperationTimeout. Prior Role
budget/deadline regression tests also pass. Mac fmt/info/fmt --check pass. The generated
interface adds only AccountService, Resource::account_service and Client::get_account_service.
No unrelated full suite or old comparison group is rerun for this additive model.

两平台各 18 项为 13/4/1：正常字段/默认值、两条实际集合链、四项错误类型和原路径差异。
检查精确服务/分页 GET，成员顺序/重复/内联/部分成功；Go 并发只核对次数并保存实际顺序。
各 19 项相关测试（旧 13 + 新 6）通过，包含新 GET 两项限额及旧 Role 两项限额回归。
四项双方拒绝仅分类记录，不称完整错误一致；不重跑无关全套。

[service]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/accountservice.go#L202
[decode]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/accountservice.go#L405
[get]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/accountservice.go#L459
