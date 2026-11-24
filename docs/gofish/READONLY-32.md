# KeyService reads and NVMe-oF navigation / KeyService 读取与 NVMe-oF 导航

Historical batch / 历史批次 32. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.key_service()` exposes ODataContext, ODataType and OEM while retaining the original
Resource. `client.get_key_service(uri)` applies existing aggregate-byte, operation-deadline,
path and transport restrictions. `list_referenced_key_services(uri)` uses the shared
TypedCollection with successful items and per-URI failures.

`service.nvmeof_key_policies(client)` and `service.nvmeof_secrets(client)` follow only their
own advertised Link. Missing, null or empty links return nil items without a GET. Nonempty
`@odata.id` wins over href; otherwise href is used. Pagination, inline Id-bearing members,
order, duplicates and partial failures reuse the existing KeyPolicy and Key readers. Each
public read keeps its own operation budget; no new cross-call shared budget is introduced.

The Key model still returns KeyString unchanged, but does not interpret, install or use it.
The comparison projections deliberately include only URI, Id and KeyType for secret items,
never KeyString. No policy is applied and no key operation is performed. KeyService declares
no Update method.

KeyService 提供 OData/OEM 和有界直接/集合读取。两条 NVMe-oF 导航仅跟随各自显式链接，
空链接零请求，非空 @odata.id 优先于 href。分页、内联、顺序、重复和部分失败复用既有
KeyPolicy 与 Key 读取器，每次公开读取保持独立预算。KeyString 仍按既有模型原样返回，
但不解释、安装或使用；对照投影仅含 URI、Id 和 KeyType。未应用策略或执行密钥操作。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 16 synthetic cases. It records
14 selected agreements, 1 cases rejected by both clients and
1 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_key_service.mbtx
```

留存的 Linux x86_64 报告覆盖 16 项合成用例。14 项选定观测一致，
1 项双方拒绝，1 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
