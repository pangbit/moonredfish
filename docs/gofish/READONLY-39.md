# BootOption metadata and RelatedItem navigation / BootOption 元数据与 RelatedItem 导航

Historical batch / 历史批次 39. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.boot_option()` now includes ODataContext, ODataType, OEM and RelatedItemCount,
with Entity and independently fetched raw bytes through Resource. The count maps Go `int` to
Int64 and uses zero for missing or null input. Explicit zero and negative values are retained;
fractional and overflowing inputs are rejected. Comparison reports the count as a decimal string
to avoid JSON number representation differences.

`client.get_boot_option(uri)` applies existing aggregate-byte, operation-deadline, path and
transport restrictions. `list_referenced_boot_options(uri)` uses the shared TypedCollection.
`option.related_item(client)` reads only the top-level RelatedItem array in link order, with
duplicates and partial per-URI failures. The existing `client.boot_options(system)` Field API
is unchanged. BootOption.Update is not implemented, and no boot order or boot setting is changed.

BootOption 已补全 OData/OEM、Entity/RawData 和 RelatedItemCount。计数使用 Int64，缺失/null
为零，显式 0 和负数保留，错误小数和溢出拒绝；对照以十进制字符串比较语义值。直接 GET
与集合复用有界实现；related_item 按顶层链接顺序保留重复和部分失败，原 boot_options
签名不变。Update 未实现，不修改启动顺序或启动设置。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 17 synthetic cases. It records
11 selected agreements, 3 cases rejected by both clients and
3 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_boot_option.mbtx
```

留存的 Linux x86_64 报告覆盖 17 项合成用例。11 项选定观测一致，
3 项双方拒绝，3 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`missing`, `null`, `outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
