# AccountService numeric policy reads / 账户服务数值策略读取

Historical batch / 历史批次 25. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Selected fields / 选定字段

The pinned [AccountService][service] declares all eight numeric policy fields and the
related lockout reset flag below. The existing typed view lacked these public settings;
this batch adds their reported values using the same Resource decoder and bounded GET.
It never applies the policy or enforces relationships between reported fields.

| GoFish / 字段 | MoonBit field / 字段 | Type and absent/null / 类型与默认值 |
| --- | --- | --- |
| AccountLockoutCounterResetAfter | account_lockout_counter_reset_after | uint → Field[UInt64], Value(0) |
| AuthFailureLoggingThreshold | auth_failure_logging_threshold | uint → Field[UInt64], Value(0) |
| EnforcePasswordHistoryCount | enforce_password_history_count | uint → Field[UInt64], Value(0) |
| MaxPasswordLength | max_password_length | uint → Field[UInt64], Value(0) |
| MinPasswordLength | min_password_length | uint → Field[UInt64], Value(0) |
| AccountLockoutDuration | account_lockout_duration | *uint → Field[UInt64], Null |
| AccountLockoutThreshold | account_lockout_threshold | *uint → Field[UInt64], Null |
| PasswordExpirationDays | password_expiration_days | *int → Field[Int64], Null |
| AccountLockoutCounterResetEnabled | account_lockout_counter_reset_enabled | bool → Field[Bool], Value(false) |

An explicit zero pointer value remains Value(0), distinct from absent/null. The reset
flag's comment describes an absent default of true, but the [actual unmarshal][decode]
does not assign it: both actual GetAccountService runs yield false for absent/null.
Negative PasswordExpirationDays and contradictory lengths/times are retained as reported
by GoFish, without inferring validity, effective authentication or a configuration change.
This follows the fixed implementation; no DMTF defect exception is asserted.

补齐八项公开数值策略及相关复位开关，按实际 uint/*uint/*int/bool 类型读取。标量缺失/null
为零/false，可空数值缺失/null 为 Null，显式 0 为 Value(0)。复位开关注释写 true，实际
Unmarshal/Get 为 false；本批按实际行为对齐。负密码有效天数、相互矛盾的密码长度/锁定时间
原样报告，不推导配置有效性或应用策略，不新增秘密字段、不认定 DMTF 例外。

## Integer and public API contract / 整数与公开契约

Both measured Go hosts are 64-bit (Darwin arm64 and OrbStack Linux x86_64), so uint/*uint
are represented with UInt64 and *int with Int64. No 32-bit Go behavior is verified.
The new private model_unsigned decoder follows existing model_integer: preserved JSON
integer spelling is parsed directly in base 10, with range/type failures reported as
InvalidResponse. Existing model_integer/model_optional handle the signed pointer. The
transport already preserves numeric wire spelling; it is unchanged. No global mode or
new validation framework is added.

All seven unsigned fields retain the sampled values 0, 9007199254740993, 9223372036854775808,
18446744073709551614 and 18446744073709551615. Signed endpoint, -1 and -0 observations
are exact. Comparison adapters expose decimal strings, so JSON binary64 rounding cannot
hide low-bit differences. The report also retains each exact response body and digest.
For caller-created JSON without a preserved spelling, only its actual finite integral
Double value in range is available; lost precision or original notation cannot be recovered.
This batch does not claim every integer, spelling, malformed value or in-memory JSON case
was measured. Fraction/exponent tests use 1.0/1e2, not an exhaustive grammar campaign.

The existing AccountService view gains nine fields; get_account_service, account_service(root),
accounts and roles signatures remain unchanged and existing repository callers need no
migration. The compiled public example reads numeric defaults. The direct GET still uses
read_resource with ReadBudget and the operation deadline. URI/TLS/credential checks and
navigation budgets are unchanged; each public read has its own operation budget.

两平台均为 64 位，UInt64/Int64 保留范围；不声称 32 位参考行为。复用现有有符号/可空解码，
仅补最小无符号解析。GET 的原预算/期限/路径校验未改。数值观测用十进制字符串并保存原始
正文，覆盖上述选定端点与表示；不代表全部整数/语法或失去原始表示的内存 JSON 都已验证。
公开 GET/导航签名不变，视图新增九字段，无仓内调用迁移，也不改变跨调用预算契约。

## Actual checks and comparisons / 实际检查与对照

Both hosts pass native check and **23 affected tests** (the previous 19 plus four numeric
model tests), including the existing AccountService and Role total-byte/deadline regressions.
Mac fmt/info/fmt --check pass. The only generated public-interface change is nine fields.
No transport, path, session or owner-navigation implementation is modified.

`moon run tools/test_account_policy.mbtx <report.json>` runs actual native
get_account_service and fixed GoFish GetAccountService on fresh GET-only loopback servers.
Both hosts have **27 cases: 14 same selected observations / 12 both reject / 1 retained path**.

- Thirteen successful numeric/default cases cover absent/null, explicit zero, a reported
  policy, inconsistent reported relationships, four large unsigned values applied to all
  seven uint/*uint fields, signed endpoints, negative days and signed negative zero.
- Twelve reject cases cover selected unsigned negative/-0/fraction/exponent/overflow/
  string/bool inputs, signed fraction/exponent/upper/lower overflow and a wrong reset type.
  Native InvalidResponse and Go json_type remain different error representations.
- One HTTP 403 shares the selected HTTP category. Native refuses /outside with no GET;
  Go requests it on the same loopback origin. This path-policy difference stays open.

The unchanged prior runner is separately executed under the new commit: **18 affected
service/navigation cases remain 13 same / 4 both reject / 1 path** per host. Actual typed
Accounts/Roles chains retain two-page order, inline members, duplicate GETs and partial
results with per-URI failures. Go's actual concurrent member request order is saved and
counts checked; scheduling equivalence remains unverified. Only these affected groups run.

两平台 check/23 测试通过（旧 19 + 新 4，包含 GET 与 Role 限额回归）。数值对照各 27 项
为 14/12/1，另各 18 项既有服务/导航回归为 13/4/1；核对真实 GET 轨迹，Go 并发仅核次数。
双方拒绝仅为选定错误分类，不称完整错误一致；路径差异保留，不重跑无关全套。

[service]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/accountservice.go#L202
[decode]: https://github.com/stmcginnis/gofish/blob/4cc897fb5c172996e8f34a31a5d1012b45a287a7/schemas/accountservice.go#L405
