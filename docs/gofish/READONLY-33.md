# SessionService reads and Sessions navigation / SessionService 读取与会话导航

Historical batch / 历史批次 33. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.session_service()` exposes AbsoluteSessionTimeout and SessionTimeout as UInt64,
AbsoluteSessionTimeoutEnabled and ServiceEnabled as booleans, selected Status strings, and
OData/OEM metadata. Missing and null scalars use Go zero/false defaults; exact wire-number
parsing preserves the selected UInt64 maximum and rejects negative, overflow, fractional,
exponent and string forms. Status currently selects State, Health and HealthRollup rather than
the complete Status model. Entity and RawData remain available through Resource.

`client.get_session_service(uri)` applies existing byte, operation, path and transport limits.
`list_referenced_session_services(uri)` uses the shared TypedCollection.
`service.sessions(client)` follows only its explicit Sessions link: empty links return nil
items without a GET, nonempty `@odata.id` wins over href, and collection behavior reuses the
existing Session reader. It does not call ServiceRoot discovery or construct a fallback URI.
Password and Token remain outside the typed Session view and comparison projections.
SessionService.Update is not implemented and no session is created or deleted by these APIs.

SessionService 提供精确 UInt64 超时、启用标志、选定 Status 和 OData/OEM。缺失/null 标量
按 Go 零值处理，UInt64 上限精确保留，非法数值形式拒绝。Status 当前仅含三个状态字符串。
直接/集合读取复用有界实现；sessions(client) 仅跟随显式链接，不使用 ServiceRoot 发现或
构造回退 URI。Password、Token 不进入类型视图或对照投影；Update 未实现，本批不创建或
删除会话。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 20 synthetic cases. It records
15 selected agreements, 4 cases rejected by both clients and
1 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_session_service.mbtx
```

留存的 Linux x86_64 报告覆盖 20 项合成用例。15 项选定观测一致，
4 项双方拒绝，1 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
