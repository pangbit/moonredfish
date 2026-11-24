# Account Role nil navigation and SNMP metadata / 账户角色 nil 导航与 SNMP 元数据

Historical batch / 历史批次 23. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Fixed reference and implementation / 固定参考与实现

[ManagerAccount.UnmarshalJSON][account-decode] decodes Links.Role as Link. [Link][link]
selects nonempty @odata.id, otherwise href. [ManagerAccount.Role][role] returns nil when
that decoded URI is empty, otherwise calls GetObject[Role]; it does not consume inline
Role data or infer a URI from RoleId. The old native path used linked_resource and
returned Missing for an absent link. It also did not implement Link's empty/nil selection.

The DMTF ManagerAccount schema defines the Role link and the SNMP metadata.
`Client::account_role` reads the declared role URI with a shared response budget
and operation deadline. An absent or empty link returns `Null` without a GET.
The URI is used even if the link object also contains inline role fields.
[ManagerAccount schema](https://redfish.dmtf.org/schemas/v1/ManagerAccount.v1_14_1.json) · [MoonRedfish role reader](../../account_links.mbt)

DMTF ManagerAccount 定义了 Role 链接与 SNMP 元数据。调用方可通过
`Client::account_role` 读取声明的角色 URI。链接缺失或为空时返回 `Null`；
有 URI 时沿链接读取，并受响应字节预算与操作期限约束。下文列出对应的边界用例。

The six role business fields already had typed read views. The adjacent missing normal
account model was [SNMPUserInfo][snmp], referenced by ManagerAccount.SNMP. This batch adds
ManagerAccount.snmp and the six-field SNMPUserInfo view, using the existing model decoders:

| GoFish field / 参考字段 | MoonBit field / 字段 | Value / 值 |
| --- | --- | --- |
| AuthenticationKey | authentication_key | Field[String], absent/null becomes Value("") |
| AuthenticationKeySet | authentication_key_set | Field[Bool], absent/null becomes Value(false) |
| AuthenticationProtocol | authentication_protocol | Field[String], unknown values retained |
| EncryptionKey | encryption_key | Field[String], absent/null becomes Value("") |
| EncryptionKeySet | encryption_key_set | Field[Bool], absent/null becomes Value(false) |
| EncryptionProtocol | encryption_protocol | Field[String], unknown values retained |

Absent/null SNMP becomes a zero-valued struct. snmp.json retains the selected object
(empty for absent/null); account.resource.json retains original presence and all raw values.
SNMP is parsed regardless of AccountTypes, matching Go's struct decoding. Protocol strings
and key-set flags remain independent reported values; no effective authorization or policy
is inferred. Malformed selected object/scalar types now fail account decoding rather than
being ignored, including through existing typed GET and collection readers.

Go's protocol types are string aliases with public constants; this batch retains open
strings and does not map those alias/constant APIs. The reference says key values shall be
null in responses. Every wire key value in this batch is absent/null; only those key-field
defaults are directly compared. Non-null returned key strings are not separately verified.
The model uses ordinary string decoding without conversion or use. No credentials are read
from a real service, no keys generated/installed, and no SNMP requests or configuration occur.

角色已有六个业务字段，本批选择相邻缺口 SNMP 嵌套模型，新增六字段。缺失/null 为零值结构，
标量按 Go 零值；保留未知协议字符串、独立 key-set 布尔及原 JSON，不根据 AccountTypes
过滤或推导策略。选定字段错误类型现在会使解析失败，直接 GET 与集合复用相同解析器。
协议别名/常量 API 仍未映射。密钥在线路夹具中均为缺失/null，只直接核验这两字段的默认值；
未验证非空返回密钥字符串，不执行密钥或 SNMP 操作，不读取实机凭据。

## Public contract and caller migration / 公开契约与调用迁移

Client::account_role(account) keeps Field[Role]. Value(role) means a fetched role; Null
represents Go nil for missing/null/empty Links.Role. Callers previously using Missing to
detect advertisement must inspect account.json instead. The sole prior in-repo caller in
examples/compare/account.mbt now projects Null as nil, and the old account fixture's expected
nil observation is updated. The new comparison also calls the public method directly.
No other existing public signature changes. ManagerAccount adds snmp; its selected parsing
is stricter for the newly typed object/fields. The SNMP doc example compiles.

account_role 签名保持 Field[Role]，Value 是 GET 结果，Null 是空链接的 Go nil；原来依赖
Missing 判断链接是否声明的调用方应检查 account.json。仓内唯一旧调用与旧夹具预期均迁移。
ManagerAccount 新增 snmp，其新增字段类型参与解析校验；没有其他既有公开签名变化。

## Targeted observations / 定向观测

`moon run tools/test_account_settings.mbtx <report.json>` runs actual native and pinned
GoFish APIs against fresh loopback servers. Each host has **26 cases: 22 same selected
observations / 3 both reject / 1 known path difference**:

- Thirteen Role cases: absent/null Links, absent/null Role, empty id/both links, href,
  empty-id href fallback, URI precedence, inline with/without URI, HTTP denial and /outside.
  Exact sequential GETs are asserted, including no inferred RoleId/AlternateRoleId, action
  or decoy-link request. The /outside case records native rejection/no GET and Go's same-host GET.
- Eleven SNMP GETs: absent/null/empty/defaults, full reported settings with null keys, null
  scalars, future protocols, independent flags and settings alongside unrelated AccountTypes;
  three malformed selected types are rejected by both, with InvalidResponse versus Go JSON
  type-error categories retained.
- Two account collection chains: direct and AccountService.Accounts. Paged inline/fetched
  SNMP models preserve service order and duplicates; a denied member retains other accounts
  and its per-URI HTTP failure. Native member order is checked exactly; Go member GET counts
  are checked with its actual concurrent order saved. Scheduling equivalence is not claimed.

`moon run tools/test_account_navigation.mbtx <report.json>` separately passes the existing
**22 selected Accounts/Roles navigation cases** on each host. They cover nil, empty, Link
selection, inline, pagination, duplicates and partial results. The runner only gains hashes
for the new source dependencies; fixtures, reference calls and selected observations are unchanged.

The old role_link_absent presence contract is repaired by the new nil implementation and
Role missing-link comparison. This is a new selected-input observation, not a rerun or rewrite
of the historical 34-case report. The original unsafe_role_link path contract remains open
and is directly represented by role_outside. No current 34-case total is claimed. The previous
malformed-error cases and other unselected owner/model validation differences remain.

两平台各 26 项为 22/3/1；Role 检查精确 GET 与空链接无请求，SNMP 正常读取与两条集合链
保留内联、分页、重复及部分结果。另各 22 项既有账户/角色集合回归通过。原角色链接缺失
契约由本批新输入核验；不将其冒充旧 34 项完整重跑，也不改历史报告。账户路径差异及既有
畸形错误表示、未选字段/完整拥有者校验仍保留，调度不称一致。

## Role read budget and deadline / 角色读取预算与期限

The nonempty Role branch initially bypassed `linked_resource` and dropped
`max_total_response_bytes` and `operation_timeout_ms`. Per-request limits and URI/auth
checks still applied. The original 26 selected comparisons used default limits and
did not expose this failure; they are not evidence that the aggregate limits survived.

The repair restores the same ReadBudget and
@async.with_timeout/OperationTimeout mechanism around read_resource(path, budget~).role().
Link selection, empty-link Null, GET/inline behavior and Field[Role] are unchanged.
No shared transport/parser, direct GET contract or global compatibility mode changes.
The sibling accounts/roles typed collections still use their existing bounded reader;
the SNMP model introduces no network request. No broader navigation refactor was made.

Two loopback regression tests assert the actual error constructors and one GET each:

- A 105-byte role response with max_total_response_bytes=64 and max_response_bytes=4096
  must raise TotalResponseTooLarge.
- A 300 ms mock delay with operation_timeout_ms=50 and timeout_ms=1500 must raise
  OperationTimeout.

[account-decode]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manageraccount.go#L210
[role]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manageraccount.go#L361
[link]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/types.go#L21
[snmp]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manageraccount.go#L397
