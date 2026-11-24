# Key metadata and enum domain / Key 元数据与枚举域

Historical batch / 历史批次 30. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`Key` now exposes ODataContext, ODataType and OEM alongside the existing KeyString, KeyType,
UserDescription, NVMeoF and SSH fields. `Key.resource` provides the Entity representation and
`raw_data()` returns exact independently fetched response bytes; caller-created resources return
empty bytes. OEM retains missing, null and concrete JSON states. Existing scalar, zero-struct,
nil/empty slice and null-string-member behavior is unchanged.

Five string aliases cover the complete enum declarations used by this resource family:

| Type / 类型 | Constants / 常量 |
| --- | ---: |
| ECDSACurveType | 12 NIST curve names |
| KeyType | NVMeoF, SSH |
| SSHAlgoKeyType | RSA, DSA, ECDSA, Ed25519 |
| NVMeoFSecureHashType | SHA256, SHA384, SHA512 |
| NVMeoFSecurityProtocolType | DHHC, TLS_PSK, OEM |

KeyType, KeyNVMeoF.secure_hash_allow_list and security_protocol_type now use their declared
aliases. The hash and protocol declarations originate in the pinned `schemas/keypolicy.go`,
whose exact source hash is checked alongside `schemas/key.go`. Unknown wire strings remain
unchanged. KeyString is still returned without parsing and may contain sensitive material;
no key is installed, interpreted or used for authentication. Key.Update remains unmapped.

Key 已补全 OData/OEM，并经 resource 提供 Entity 和独立响应原始字节；OEM 保留缺失、null
和具体 JSON。五个字符串枚举别名覆盖 24 个固定常量，NVMe-oF 哈希列表及协议字段使用声明
类型。哈希和协议声明来自固定 keypolicy.go，报告同时校验两个上游文件哈希。未知字符串
不变。KeyString 仍可能含敏感材料，仅原样返回，不解析、安装或用于认证；Key.Update 未映射。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 18 synthetic cases. It records
12 selected agreements, 6 cases rejected by both clients and
0 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_key.mbtx
```

留存的 Linux x86_64 报告覆盖 18 项合成用例。12 项选定观测一致，
6 项双方拒绝，0 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
