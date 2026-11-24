# TaskService metadata and Tasks navigation / TaskService 元数据与任务导航

Historical batch / 历史批次 36. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.task_service()` now also exposes ODataContext, ODataType and OEM while retaining
the original Resource for Entity and RawData. TaskServiceOverWritePolicy is a string alias
with ManualTaskServiceOverWritePolicy and OldestTaskServiceOverWritePolicy constants.
Unknown policy strings remain unchanged.

`client.get_task_service(uri)` applies existing aggregate-byte, operation-deadline, path and
transport restrictions. `list_referenced_task_services(uri)` uses the shared TypedCollection.
`service.tasks(client)` reads only the explicit Tasks link through the shared typed reader,
with nil links returning no items and no GET. The existing `client.tasks(resource)` Field API
is unchanged; new callers can use the typed method to inspect `.items` and `.failures`.

Existing Int32 numeric bounds and legacy Field defaults are intentionally preserved rather
than silently rewriting them to UInt64 or Go zero values. Update and DeleteAllCompletedTasks
are not implemented. No monitor is polled, no task is mutated and no payload is replayed.

TaskService 已补全 OData/OEM、Entity/RawData 和 Manual/Oldest 策略枚举，未知字符串不变。
直接 GET 与服务集合复用有界读取器；service.tasks(client) 新增类型化集合视图，原
client.tasks(resource) Field 签名不变。旧 Int32 数值边界及 Field 默认值明确保留，不静默
改写。Update 和 DeleteAllCompletedTasks 未实现，不轮询 monitor、不修改任务或回放 Payload。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 22 synthetic cases. It records
15 selected agreements, 1 cases rejected by both clients and
6 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_task_service.mbtx
```

留存的 Linux x86_64 报告覆盖 22 项合成用例。15 项选定观测一致，
1 项双方拒绝，6 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`missing`, `null`, `outside`, `auto_int32_overflow`, `auto_uint64_max`, `monitor_uint64_max`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
