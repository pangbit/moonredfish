# SettingsAttributes helpers / SettingsAttributes 辅助方法

Historical batch / 历史批次 35. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Helper contract / 辅助方法契约

`SettingsAttributes::from_json` creates a JSON-backed map with String, Float64, Int and Bool
helpers. Missing keys return `""`, `0.0`, `0` or `false` as appropriate. String implements the
measured Go `%v` representation for JSON values: raw strings, booleans, `<nil>`, arrays and
recursively formatted maps. Map keys are ordered by their actual UTF-8 bytes, not by length or
UTF-16 code units.

Float formatting follows Go's shortest representation and exponent thresholds: decimal exponent
less than -4 or at least 6 selects scientific notation, with an explicit sign and at least two
exponent digits. Negative zero is preserved. The comparison includes nested containers, Unicode
keys, the safe-integer boundary, subnormal-boundary and maximum-double samples.

Float64 accepts only numbers and raises `ExpectedNumber` for present non-number values,
translating Go's type-assertion panic without retaining the raw value. Int truncates toward zero
and reproduces the measured host-specific conversion:

| Input / 输入 | Linux Go and MoonBit | macOS Go and MoonBit |
| --- | --- | --- |
| Positive overflow / 正溢出 | Int64 min | Int64 max |
| Negative overflow / 负溢出 | Int64 min | Int64 min |

The implementation uses the existing `@async.platform` runtime enum. The `.mbtx` orchestrator
selects expected values from `uname` because it runs on Wasm rather than the native target.
Non-JSON Go values, including NaN supplied directly as `any`, are outside this public
JSON-backed contract. Bool accepts true, 1 and enabled case-insensitively without trimming.

SettingsAttributes 已支持 JSON 映射的四种辅助方法。String 对齐 Go %v 的标量、数组和递归
Map 表示，键按真实 UTF-8 字节排序；浮点指数阈值、符号、位数和负零均经验证。Float64 对
非数值抛出 ExpectedNumber，Int 小数向零截断。Linux 正溢出为 Int64 最小值，macOS 为最大值，
负溢出均为最小值；实现使用 @async.platform，Wasm 编排器用 uname 选择预期。直接以 Go any
提供的 NaN 等非 JSON 值不在公开契约内。Bool 不修剪输入，仅识别 true、1、enabled。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 44 synthetic cases. It records
38 selected agreements, 6 cases rejected by both clients and
0 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_settings_attributes.mbtx
```

留存的 Linux x86_64 报告覆盖 44 项合成用例。38 项选定观测一致，
6 项双方拒绝，0 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
