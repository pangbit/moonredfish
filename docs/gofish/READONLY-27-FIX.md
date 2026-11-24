# Batch 27 MFA case matching / 批次 27 MFA 字段大小写

GoFish v0.27.0 returned `true` for Google Authenticator `enabled` in the
synthetic `case_aliases` fixture. The affected MoonRedfish decoder returned
`false`. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

The six MFA views, their parent and child field names, and the two nested
certificate links now recognize Go's case variants in input order. This
includes the Go folds of the Kelvin sign and long s in selected names.

- A non-null value updates the scalar. Null leaves an assigned scalar intact
  and clears the nullable TOTP interval. An incompatible type still fails if a
  valid spelling follows it.
- Ordinary settings objects merge. The client-certificate and SecurID custom
  objects replace the prior value, including reset to defaults on null.
- The two certificate links recognize folded `@odata.id` and `href`. A
  nonempty ID wins. Navigation still uses the existing collection reader and
  its path, response budget and deadline checks.

Same-input probes established the Go behavior before the patch. The regression
test also verifies that the original `Resource.json` keys are retained.
Identical duplicate keys, other resources and fields, invalid UTF-8, trailing
data and the other B09 and error-interface differences are outside this fix.

同一合成输入在旧版读到 `false`，固定 GoFish 读到 `true`。修复覆盖本批六个 MFA
视图及两处证书链接。规范拼写与异体依据输入顺序更新。普通标量遇 null 保留原值，
可空 TOTP 步长遇 null 清空。普通嵌套对象合并，客户端证书和 SecurID 按 GoFish 的
自定义解码整组替换。错误类型不会因后续出现正确类型而被忽略。原 JSON 和既有读取
限制继续保留。B09 的其他字段、同名重复键、坏 UTF-8、尾随数据和完整错误接口仍待处理。
