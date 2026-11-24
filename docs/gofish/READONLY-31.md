# KeyPolicy read model / KeyPolicy 只读模型

Historical batch / 历史批次 31. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Complete read-only family / 完整只读资源族

`resource.key_policy()` now decodes every KeyPolicy data field: IsDefault, KeyPolicyType,
NVMeoF, ODataContext, ODataType and OEM. Entity and RawData remain available through
`KeyPolicy.resource`. `client.get_key_policy(uri)` applies the existing aggregate-byte,
operation-deadline, path and transport restrictions. `list_referenced_key_policys(uri)`
preserves the pinned GoFish spelling and returns the shared TypedCollection with items and
per-URI failures.

NVMeoF contains six typed allow lists: cipher suites, DH groups, OEM security protocols,
secure hashes, security protocols and security transports. Missing/null lists remain nil;
empty lists, order, duplicates and null members as empty strings are retained. The remaining
ten constants cover NVMeoFKeyPolicyType, two TLS cipher suites, five FFDHE groups and TLSv2/v3
transports. Unknown wire strings are not rejected or normalized.

IsDefault is reported without applying a policy or changing a default. KeyPolicy.Update is
not implemented. No key is created, interpreted, installed or used for authentication.

KeyPolicy 的全部数据字段已进入只读视图，Entity/RawData 由 Resource 保留。直接 GET 复用
字节、期限、路径和传输限制；ListReferencedKeyPolicys 保留固定 GoFish 拼写并返回共享
TypedCollection。六类允许列表使用声明枚举类型，nil 与空列表保持区分，顺序、重复及 null
成员空串保留。十个剩余常量全部覆盖，未知字符串不变。IsDefault 仅作报告，不应用或修改
策略；KeyPolicy.Update 及所有密钥操作仍未实现。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 20 synthetic cases. It records
15 selected agreements, 4 cases rejected by both clients and
1 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_key_policy.mbtx
```

留存的 Linux x86_64 报告覆盖 20 项合成用例。15 项选定观测一致，
4 项双方拒绝，1 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
