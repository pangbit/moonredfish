# AccountService MFA read views / 账户服务 MFA 只读视图

Historical batch / 历史批次 27. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Read contract / 读取契约

`AccountService.multi_factor_auth` exposes six nested settings objects from the
[pinned GoFish AccountService]. Google and Microsoft share the MoonBit
`AuthenticatorSettings` type and each has its own value. The projection reads
14 properties:

| Settings / 设置 | Reported fields / 读取字段 |
| --- | --- |
| ClientCertificate | CertificateMappingAttribute, Enabled, RespondToUnauthenticatedClients |
| GoogleAuthenticator | Enabled, SecretKeySet |
| MicrosoftAuthenticator | Enabled, SecretKeySet |
| OneTimePasscode | Enabled |
| SecurID | ClientId, ClientSecretSet, Enabled, ServerURI |
| TimeBasedOneTimePassword | Enabled, TimeStepSeconds |

Missing and null objects decode as zero-valued structs. Missing and null
scalar fields read as `false` or `""` in the typed view. In particular,
`RespondToUnauthenticatedClients` reads as `false` when absent in the pinned
GoFish struct. `TimeStepSeconds` is Go `*uint`, mapped to `Field[UInt64]` for the
64-bit reference. It reads as `Null` when missing or null and preserves zero
when explicitly reported. These are values from the reference decoder and do not
determine effective authentication behavior. Original property presence remains
available in `AccountService.resource.json`. The three secret value fields are
outside the typed view. The fixtures use only absent and null secret values.

The new fields are available through `client.get_account_service(uri)` and through
`resource.account_service()` on an already read resource. An inline AccountService
with an Id and no URI can be decoded without another GET. Its embedded settings
do not treat the parent URI as a request path.

客户端证书、Google 与 Microsoft Authenticator、一次性验证码、RSA SecurID 和 TOTP 六个
嵌套视图共读取 14 个属性。缺失/null 对象使用零值，缺失/null 布尔和字符串分别读为
`false` 和空串。按照固定 GoFish 的实际解码，缺失的 `RespondToUnauthenticatedClients`
读取为 `false`，缺失/null 的 TOTP 时间步长为 `Null`，显式 0 保留。服务原 JSON 可用于
区分字段是否存在。这些值用于读取展示。三种秘密值未类型化，夹具仅用缺失或 null。
直接 GET 与内联无 URI 的账户服务均可取得新视图。

## Certificate collections / 证书集合

Both certificate settings views accept the existing Redfish client explicitly,
matching the dependency in GoFish's two certificate methods.

```mbt nocheck
let service = client.get_account_service(service_uri)
let mfa = service.multi_factor_auth
let client_ca = mfa.client_certificate.certificates(client)
let securid_ca = mfa.secur_id.certificates(client)
// Inspect .items and .failures on each result.
```

The methods use only their own nested Certificates link. A nonempty
`@odata.id` wins over `href`. Missing, null and empty links return `Null` items
with an empty failure map and no GET. The existing typed collection reader
handles paging, duplicate member links, inline members, partial items and
per-URI failures under the existing response budgets, operation deadline and
path checks. `SecurID.ServerURI` is reported separately and is never a target in
this read path.

两个 `certificates(client)` 分别读取自身嵌套的 Certificates 链接。空链接零请求，
非空 `@odata.id` 优先，其次 `href`。分页、顺序、重复项、内联成员和部分成功复用既有
集合读取器。调用方读取 `.items` 和 `.failures`，请求继续受预算、期限和路径检查约束。
SecurID 的 `ServerURI` 仅作为返回数据保留。

[pinned GoFish AccountService]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/accountservice.go
