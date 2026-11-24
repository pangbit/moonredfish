# Settings models and maintenance links / Settings 模型与维护窗口链接

Historical batch / 历史批次 34. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

The batch adds read-only JSON decoders for Settings, MaintenanceWindow,
OperationApplyTimeSupport and PreferredApplyTime, with all ten SettingsApplyTime and
OperationApplyTime constants. Durations use exact UInt64 decoding. Apply-time lists retain nil
versus empty, order, duplicates and null members as empty strings. Unknown values remain strings.

Settings.Messages reuses the existing selected Message decoder. An initial comparison exposed a
real default mismatch: an absent Messages property produced Missing instead of Go's nil slice.
The decoder now returns Null for both absent and null Messages, with an explicit regression
assertion. Empty message arrays remain Value([]).

SettingsObject follows the pinned custom Unmarshal's Link extraction rather than ordinary string
decoding. It is returned as metadata and never used for PUT or PATCH. Both
`settings.maintenance_window_resource(client)` and
`support.maintenance_window_resource(client)` return a generic Resource or Null. Empty links do
not issue a GET; inline fields in a Link do not replace the advertised request. No settings or
operation is applied. GoFish declares no standalone GetSettings or ListReferencedSettings API
in this file, so the comparison adapters decode raw JSON without inventing such public methods.

四类模型及十个常量已提供只读解码，时长使用精确 UInt64，应用时间列表保持 nil、空数组、
顺序、重复和 null 成员空串。Messages 缺失值曾错误返回 Missing，现已按 Go nil slice 修正
为 Null 并增加回归测试；空数组仍保留。SettingsObject 按自定义 Link 规则提取，仅作元数据，
不用于 PUT/PATCH。两类维护窗口链接返回 Resource 或 Null，空链接零请求，不应用设置或操作。
参考文件没有独立 Settings GET/List API，对照适配器仅解码原始 JSON，不虚构公共入口。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 24 synthetic cases. It records
17 selected agreements, 6 cases rejected by both clients and
1 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_settings.mbtx
```

留存的 Linux x86_64 报告覆盖 24 项合成用例。17 项选定观测一致，
6 项双方拒绝，1 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
