# SecureBootDatabase metadata and navigation / SecureBootDatabase 元数据与导航

Historical batch / 历史批次 41. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.secure_boot_database()` now includes ODataContext, ODataType and OEM, with Entity
and independently fetched raw bytes through Resource. The pinned source has no RawData member
in this file; no separate field is invented. `SecureBootDatabaseResetKeysType` is a string alias
with ResetAllKeysToDefault and DeleteAllKeys constants. Defining these reported values does not
implement a key reset.

`client.get_secure_boot_database(uri)` applies existing aggregate-byte, operation-deadline,
path and transport restrictions. `list_referenced_secure_boot_databases(uri)` uses the shared
TypedCollection. `database.certificates(client)` and `database.signatures(client)` follow only
their own explicit collection links, with nil links returning no items and no GET. Existing
Resource-based certificate and signature methods remain unchanged. ResetKeys, AddCertificate,
AddSignature and all key/database mutations are not implemented.

SecureBootDatabase 已补全 OData/OEM、Resource 提供的 Entity/RawData、重置字符串枚举和两个
常量。固定源码在此文件没有 RawData 字段，不额外虚构字段；定义重置常量也不代表实现重置。
直接 GET 与集合复用有界读取器，类型化证书/签名导航仅跟随各自显式链接，空链接零请求。
旧 Resource 导航不变，ResetKeys、AddCertificate、AddSignature 及所有密钥/数据库写操作未实现。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 18 synthetic cases. It records
14 selected agreements, 2 cases rejected by both clients and
2 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_secure_boot_database.mbtx
```

留存的 Linux x86_64 报告覆盖 18 项合成用例。14 项选定观测一致，
2 项双方拒绝，2 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`null`, `outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
