# Inline AccountService decoding / 内联账户服务解码

Historical batch / 历史批次 26-FIX. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

An inline `AccountService` with an `Id` can have an empty `Resource.uri`.
The provider decoder previously treated that empty URI as a GET path and raised
`InvalidPath` while reading the typed service view.

```json
{"AccountService":{"Id":"InlineAccounts","ServiceEnabled":true}}
```

The repair constructs the embedded provider with `service_inline_resource`.
It retains the embedded object's advertised URI, metadata and raw JSON. The
parent `client.account_service(root)` call can now return the inline resource and
`account_service()` can decode it without a second request. HTTP reads still
enforce path validation, the response budget and the operation deadline.

带 `Id` 的内联 `AccountService` 可能没有 URI。此时使用已有的内联构造器解析提供者，
保留其显式 URI、元数据和原 JSON。调用方可以直接从内联资源读取类型化视图。
实际 GET 仍遵守路径校验、响应预算和操作期限。
