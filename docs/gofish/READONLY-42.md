# Signature metadata and collections / Signature 元数据与集合

Historical batch / 历史批次 42. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.signature()` now includes ODataContext, ODataType and OEM alongside its four existing
signature fields, with Entity and independently fetched raw bytes through Resource.
`SignatureTypeRegistry` is a string alias with the UEFI constant; unknown future registry values
remain unchanged. Signature strings and types remain caller data and are not cryptographically
verified, decoded, installed or used for authentication.

`client.get_signature(uri)` applies existing aggregate-byte, operation-deadline, path and
transport restrictions. `list_referenced_signatures(uri)` uses the shared TypedCollection,
preserving inline members, order, duplicates and successful items alongside per-URI failures.
The existing SecureBootDatabase signature navigation is unchanged. The reference file declares
no mutation methods, and this batch adds no signature operation.

Signature 已补全 OData/OEM、Resource 提供的 Entity/RawData、注册表字符串别名和 UEFI 常量，
未知注册表值保持不变。直接 GET 与集合复用有界读取器，保留内联、顺序、重复及部分失败。
既有 SecureBootDatabase 签名导航不变。签名内容仅作为调用方数据，不验证、解码、安装或用于
认证；参考文件没有写方法，本批也不新增签名操作。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 11 synthetic cases. It records
7 selected agreements, 2 cases rejected by both clients and
2 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_signature.mbtx
```

留存的 Linux x86_64 报告覆盖 11 项合成用例。7 项选定观测一致，
2 项双方拒绝，2 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`null`, `outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
