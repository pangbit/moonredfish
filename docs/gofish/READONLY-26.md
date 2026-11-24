# External account provider reads / 外部账户提供者读取

Historical batch / 历史批次 26. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Selected API and fields / 选定接口与字段

The pinned [ExternalAccountProvider][provider] declares the six non-secret core fields
below, a direct GET, direct collection read and Certificates navigation. The pinned
[AccountService][service] embeds four provider structs and exposes a separate
AdditionalExternalAccountProviders collection. This batch adds that useful read chain,
reusing the existing typed collection reader and certificate navigation. It does not
contact any reported ServiceAddresses or infer which identity provider is effective.

| GoFish | MoonBit | Type and absent/null / 类型及缺失/null |
| --- | --- | --- |
| AccountProviderType | account_provider_type | string enum → Field[String], Value("") |
| Priority | priority | *uint → Field[UInt64], Null |
| Retries | retries | *int → Field[Int64], Null |
| ServiceAddresses | service_addresses | []string → Field[Array[String]], Null |
| ServiceEnabled | service_enabled | bool → Field[Bool], Value(false) |
| TimeoutSeconds | timeout_seconds | *int → Field[Int64], Null |

Explicit pointer zero remains Value(0). An empty address list remains Value([]); null
string members become empty strings. Unknown provider type strings, address order and
duplicates, and negative signed settings are retained as Go reports them, without applying
schema relationships or configuration. Existing exact unsigned/signed decoders are reused.
Both Go hosts are 64-bit; selected Priority UInt64 maximum, signed endpoints and zero are
measured with decimal-string observations. No 32-bit or exhaustive-number claim is made.

补齐提供者六项非秘密核心字段，复用既有整数、标量及字符串列表解码。可空整数区分 Null
与显式 0，地址列表区分 nil/空并保留顺序和重复，null 成员按 Go 变为空字符串。未知提供者
类型、负重试/超时原样报告，不推导有效认证或应用设置。两平台为 64 位，仅验证选定整数
端点和表示；32 位及全部数值输入仍未验证。

## Navigation and public contract / 导航与公开契约

- `resource.external_account_provider()` decodes an already fetched Resource.
- `client.get_external_account_provider(uri)` uses read_resource with ReadBudget and the
  operation deadline, preserving existing URI/TLS/credential restrictions.
- `client.list_referenced_external_account_providers(uri)` returns
  `TypedCollection[ExternalAccountProvider]` using the existing typed reader.
- `client.additional_external_account_providers(service.resource)` selects the collection
  Link's nonempty @odata.id, then href. Missing/null/empty links return nil items, with no
  collection GET. This collection does not synthesize entries from the four embedded fields.
- `client.certificates(provider.resource)` reuses the existing
  `TypedCollection[Certificate]` navigation; no certificate/key operation is introduced.

AccountService gains `active_directory`, `ldap`, `oauth2` and `tacacsplus` as
ExternalAccountProvider values. Go uses structs, so missing/null produces a zero provider,
not an optional missing result. These fields decode inline without another GET, including
an object containing only @odata.id. The embedded Resource preserves its own raw JSON and
advertised URI (empty if absent), rather than inheriting the service's URI. Existing GET
and navigation signatures are unchanged; no repository caller requires migration. The
compiled public example exercises the new direct/collection/navigation calls.

Collection results keep service item order and duplicates, Id-bearing inline members,
two-page traversal, successful items alongside per-URI HTTP failures, and previously
parsed members after a later page fails. Empty results are Null. Go's concurrent member
GETs are checked by count; native sequential request order is checked exactly. Scheduling
and concurrent use are not claimed equivalent. Each public read retains its own operation
budget; no new shared cross-call budget contract is introduced.

新增直接类型化 GET、提供者集合和 AccountService 额外集合入口，均复用原受限读取器；
证书导航复用 certificates(provider.resource)。四个内置提供者是结构体值，缺失/null 为
零值，只有 @odata.id 的对象也不会额外 GET；原始嵌套 JSON 和自身 URI 保留。公开旧签名
不变，无仓内迁移。集合保留分页、内联、顺序重复、部分成功及逐 URI 错误；Go 并发成员
请求仅核次数，不宣称调度/并发一致。每次公开读取的预算契约保持。

## Actual checks and comparisons / 实际检查与对照

Both hosts pass native check and **29 affected tests** (the prior 23 plus five provider
tests and one compiled public example). Existing AccountService/Role budget/deadline tests
remain included. The new real provider GET is separately tested with a response exceeding
a 64-byte total budget and with a 300 ms response under a 50 ms operation deadline;
it reports TotalResponseTooLarge and OperationTimeout respectively. Mac fmt/info/fmt --check
pass. Production changes are limited to the new provider file and four AccountService views;
transport, path, session, shared collection and certificate navigation implementations are unchanged.

`moon run tools/test_external_account_provider.mbtx <report.json>` executes actual native
and GoFish GETs on fresh GET-only loopback services. Each host records **37 cases: 29 same
selected observations / seven both reject / one retained path difference**:

- Sixteen direct reads: eight successful defaults/reported/empty/null-address/integer/future
  cases, six selected type/range rejections, HTTP 403 and /outside.
- Five embedded service cases: absent/null, four reported views, link-only without GET and
  one malformed nested object rejection.
- Six direct collection cases: nil link, absent/empty Members, pagination with inline and
  duplicate fetched items, partial member denial and a later page denial retaining earlier items.
- Six AdditionalExternalAccountProviders cases: absent/null/empty links, href fallback,
  paged success and partial denial.
- Four provider certificate cases: absent/null links, paged duplicate/inline success and
  partial denial.

Native InvalidResponse and Go JSON type errors remain different error representations in
the seven rejection cases. Native refuses /outside without a GET; Go reads that same-origin
path. No safety boundary is relaxed. The unchanged AccountService runner also executes
**18 affected service/navigation regressions: 13 same / four both reject / one path** per host.
No unrelated full suite is rerun.

两平台 check/29 项相关测试通过，包含既有限额回归和新 GET 的总字节/操作期限真实调用。
提供者各 37 项为 29/7/1，服务/导航各 18 项回归为 13/4/1。拒绝仅记录选定错误分类，
/outside 策略差异保留；不称完整错误一致、不重跑无关全套。

[provider]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/externalaccountprovider.go#L16
[service]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/accountservice.go#L202
