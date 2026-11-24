# SimpleStorage model and navigation / SimpleStorage 模型与导航

Historical batch / 历史批次 43. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.simple_storage()` now covers all declarations in simplestorage.go: Devices, each
Device's Manufacturer/Model/Name/OEM/selected Status and optional CapacityBytes, OData/OEM,
UefiDevicePath and Entity with independently fetched raw bytes through Resource. CapacityBytes
maps the fixed 64-bit Go `*uint` to `Field[UInt64]`: absent/null is Null, zero is Value(0), and
the full UInt64 range is retained. Null Device array members become zero structs; nil and empty
arrays remain distinct. Selected Status strings use Go zero defaults.

`client.get_simple_storage(uri)` applies existing aggregate-byte, operation-deadline, path and
transport restrictions. `list_referenced_simple_storages(uri)` uses the shared TypedCollection.
`simple.chassis(client)` and `simple.storage(client)` follow only their independent Links.Chassis
and Links.Storage values, returning Null without a GET for empty links. They return existing
selected ChassisInfo/Storage views, not complete model parity. SimpleStorage and Storage remain
separate. No device, controller or storage setting is changed.

SimpleStorage 已覆盖 simplestorage.go 全部声明，包括 Devices、可空精确 UInt64 容量、选定
Status 字符串、OData/OEM、UefiDevicePath 及 Resource 提供的 Entity/RawData。缺失/null 容量为
Null，0 和 UInt64 上限精确保留；null 设备成员按零结构处理，nil 与空数组保持独立。直接 GET
与集合复用有界读取器，两条链接分别跟随显式 Chassis/Storage，空链接零请求并返回 Null。
链接返回既有选定视图，不代表完整模型一致；SimpleStorage 与 Storage 不合并，不修改任何
设备、控制器或存储设置。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 25 synthetic cases. It records
17 selected agreements, 5 cases rejected by both clients and
3 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_simple_storage.mbtx
```

留存的 Linux x86_64 报告覆盖 25 项合成用例。17 项选定观测一致，
5 项双方拒绝，3 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`outside`, `chassis_outside`, `storage_outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
