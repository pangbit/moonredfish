# SecureBoot metadata and database navigation / SecureBoot 元数据与数据库导航

Historical batch / 历史批次 40. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.secure_boot()` now includes ODataContext, ODataType and OEM, with Entity and
independently fetched raw bytes through Resource. Three string aliases cover the complete enum
domain:

- ResetKeysType: ResetAllKeysToDefault, DeleteAllKeys, DeletePK.
- SecureBootCurrentBootType: Enabled, Disabled.
- SecureBootModeType: SetupMode, UserMode, AuditMode, DeployedMode.

SecureBootCurrentBoot and SecureBootEnable remain separate current/next values; one is never
inferred from the other. Unknown mode strings remain unchanged. Update and ResetKeys are not
implemented and no key database or boot configuration is changed.

`client.get_secure_boot(uri)` applies existing aggregate-byte, operation-deadline, path and
transport restrictions. `list_referenced_secure_boots(uri)` uses the shared TypedCollection.
`boot.secure_boot_databases(client)` adds a typed view of the explicit collection, with nil
links returning no items and no GET. The legacy `client.secure_boot_databases(resource)` Field
method is unchanged.

SecureBoot 已补全 OData/OEM、Entity/RawData、三个枚举类型和九个常量。当前启动状态与下次
启用状态保持独立，未知模式字符串不变。直接 GET 与集合复用有界实现；secure_boot_databases
新增类型化集合视图，空链接零请求，旧 Field 方法不变。Update 和 ResetKeys 未实现，不修改
密钥数据库或启动配置。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 18 synthetic cases. It records
13 selected agreements, 2 cases rejected by both clients and
3 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_secure_boot.mbtx
```

留存的 Linux x86_64 报告覆盖 18 项合成用例。13 项选定观测一致，
2 项双方拒绝，3 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`missing`, `null`, `outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
