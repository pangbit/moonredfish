# Account and role inventory / 账户与角色清单

Historical batch / 历史批次 09. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

This batch reads selected account/role metadata and explicit links. Reported account state,
identity, privileges and certificates are data; the library does not authenticate as those
accounts or calculate effective authorization. The existing Field, strict-decoding, path,
TLS and collection contracts remain unchanged. No account, role, credential, MFA, password
or permission mutation is implemented or invoked.

本批读取账户/角色选定元数据及显式链接，不用读到的身份登录，也不计算有效权限。现有
三态、严格解码、路径、TLS 和集合契约不变，不实现或调用账户、角色、凭据、MFA、密码
或权限变更。ActionInfo 与数值的双官方覆盖缺口仍未决，未新增官方核验证据或例外。

## Public API / 公开 API

| API | Behavior / 行为 |
| --- | --- |
| `Resource::manager_account()` | 15 selected identity/state/type fields and original Resource / 15 个身份/状态/类型属性与原资源 |
| `Resource::role()` | Six reported role/privilege fields and original Resource / 6 个角色/权限属性与原资源 |
| `Client::account_service(root)` | ServiceRoot.AccountService as generic Resource / 服务根链接，返回通用 Resource |
| `Client::accounts(service)` | Explicit AccountService.Accounts collection / 账户集合 |
| `Client::roles(service)` | Explicit AccountService.Roles collection / 角色集合 |
| `Client::account_role(account)` | ManagerAccount.Links.Role singleton; no RoleId-derived URI / 显式角色单链接，不由编号拼接 URI |
| `Client::certificates(account)` | Existing reader reused for ManagerAccount.Certificates / 复用身份证书集合读取 |

Account fields: AccountExpiration, EmailAddress, OneTimePasscodeDeliveryAddress,
PasswordExpiration, PhoneNumber, RoleId, UserName, Enabled, HostBootstrapAccount, Locked,
PasswordChangeRequired, SecretKeySet, StrictAccountTypes, AccountTypes and OEMAccountTypes.
Role fields: AlternateRoleId, RoleId, IsPredefined, Restricted, AssignedPrivileges and
OemPrivileges. All use Field; unknown strings, array order, duplicates and empty values
are preserved. Original parsed JSON retains unselected properties and OEM data, not original
bytes. AccountService remains a generic resource, not a complete typed service model.

账户 15 个字段、角色 6 个字段全部使用三态，保留未知值、数组顺序、重复和空值；原解析
JSON 保留未选定及 OEM 属性，不冒充原始字节。AccountService 返回通用 Resource，不声称
完整类型化服务模型。密码、SNMP、MFABypass、Keys 等其他专用视图和导航仍未完成。

RoleId and Resource.id are not normalized to each other. A conflicting RoleId never changes
which Links.Role is fetched; inline role content is not substituted for the linked resource.
AlternateRoleId is reported text, never an automatic fallback. Restricted/AssignedPrivileges
and OemPrivileges do not grant access or account for service-specific privilege maps. A
past AccountExpiration does not overwrite Enabled; Locked and Enabled can both be true.
PasswordChangeRequired is not a request to change a password. SecretKeySet reports only a
boolean; no secret is retrieved, generated or verified. AccountTypes is not synthesized
as Redfish from a creation-default comment when absent in a GET response.

角色编号、资源 Id、链接分别保留，不由冲突编号修改请求，也不自动跟随 AlternateRoleId。
权限列表或 Restricted 不授予权限；到期时间不会改写 Enabled，Locked 与 Enabled 可以
同时报告为 true。PasswordChangeRequired 不触发改密，SecretKeySet 不读取/生成/验证
密钥。GET 缺失 AccountTypes 时不根据创建默认值注释自动补 Redfish。

Contact/identity fields and raw JSON can contain private data. Returned values are caller
owned; this is not automatic redaction. The offline example prints only synthetic counts
and presence, and this batch adds no account traversal to the live example. Collection
calls retain existing per-call operation time, cumulative byte, page and unique-member
budgets. Missing/null links avoid requests; unsafe paths and HTTP errors remain explicit;
there is no guessed fallback or automatic partial-result recovery.

身份、联系信息及原 JSON 可含私密数据，由调用方管理输出；库不自动脱敏。离线示例只
输出合成存在性和数量，未给实机示例增加账户扫描。导航复用已有预算与路径校验，不猜
路径、不绕过拒绝，不自动恢复部分结果；缺失/null 链接不发请求。

## Historical observations / 历史观测

The 31 historical synthetic loopback cases assert independently expected values/errors and GET request
multiplicities through actual native and GoFish readers. Tests cover full/missing/null/empty
fields, unknown account/privilege strings, malformed selected fields, unselected MFA data,
service inline selection, account/role pagination, explicit Role identity/link conflicts,
account certificates, duplicates, partial errors and unsafe links. An account's advertised
role, certificate and action links are not automatically followed during collection reads.
Concurrent GoFish member requests are counted separately from returned source order.
No login, credential use, account change, secret operation or control request occurs.

31 个实际场景独立断言字段、错误和请求次数，覆盖元数据、服务内嵌选择、分页、角色
链接/编号冲突、证书、重复、部分结果和危险路径。账户集合读取不会自动跟随账户携带的
角色、证书或动作链接；并发请求顺序不冒充返回顺序变化。无登录、凭据使用或控制请求。

| Concrete input / 确切输入 | GoFish | moonredfish | Existing decision |
| --- | --- | --- | --- |
| Account Enabled or Role Restricted absent/null | false | Missing / Null | D-PRESENCE |
| AccountTypes absent | nil, not synthesized Redfish | Missing | D-PRESENCE / default intent |
| AccountTypes or AssignedPrivileges `[null]` | `[""]` | InvalidResponse | D-JSON |
| MFABypass `"wrong-type"` | Whole typed account GET fails | Selected metadata readable; raw retained | D-JSON / eager versus selected decoding |
| AccountService inline Name differs from linked resource | Uses inline, no service GET | Fetches linked service | D-COLLECTION / inline resolution |
| Account RoleId conflicts with Links.Role | Fetches Links.Role | Fetches Links.Role | Same measured source choice |
| Links.Role has conflicting inline RoleId | GETs linked role | GETs linked role | Same measured source choice; unlike service resolver |
| Account collection `[A0,A0]` | Two items/GETs | One item/GET | D-COLLECTION |
| Account collection `[A0,403]` | A0 plus CollectionError | HTTP error without items | D-COLLECTION |
| Links.Role points to same-host `/outside` | Fetches role | InvalidPath before role GET | D-SAFE |

**30 new candidates; 492 P / 11,088 U / 0 V.** This is selected behavior evidence, not
complete account/role, GoFish, security-policy or hardware equivalence. Complete service
policy/provider/privilege-registry models, typed Password/SNMP/MFABypass, Keys, enums,
serialization and all control operations remain gaps. The [three review topics](DECISIONS.md)
and [unmet ActionInfo exception gate](ACTION-INFO-ROUTING-01.md) remain unchanged.

新增 30 个候选，总计 **492 P / 11,088 U / 0 V**。完整服务策略/认证源/权限注册表、
Password/SNMP/MFABypass、Keys、枚举、序列化和所有控制仍有缺口。三个审阅主题及
ActionInfo 双参考未满足结论不变，不宣称官方已核实或完整一致。

Reference headers: [ManagerAccount.v1_14_1 / 2025.2](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/manageraccount.go),
[Role.v1_3_3 / 2020.4](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/role.go),
[AccountService.v1_18_1 / 2025.1](https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/accountservice.go).
