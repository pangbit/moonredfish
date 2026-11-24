# Task metadata and navigation / Task 元数据与导航

Historical batch / 历史批次 37. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.task()` now includes ODataContext, ODataType and OEM, with Entity retained in
Resource. All 13 TaskState constants are available through the TaskState string alias; unknown
state strings remain unchanged.

Payload exposes only HTTPOperation and TargetURI. HTTPHeaders and JSONBody remain untyped and
outside comparison projections because they can contain credentials or private request data.
Payload itself uses a zero struct when missing or null. The original Resource remains available
to callers that explicitly need the raw representation, but this batch adds no secret-emitting
projection or payload execution.

`client.get_task(uri)` applies existing aggregate-byte, operation-deadline, path and transport
limits. `list_referenced_tasks(uri)` uses the shared TypedCollection. `task.sub_tasks(client)`
reads only the explicit SubTasks collection without recursive descendants, and
`task.created_resources(client)` follows CreatedResources in link order as generic Entity values.
Legacy Field-based `client.sub_tasks` and `client.task_created_resources` signatures are unchanged.
No monitor is polled and no task is mutated.

Task 已补全 OData/OEM、Entity 和全部 13 个状态常量，未知状态不变。Payload 仅暴露
HttpOperation/TargetURI；HTTPHeaders 和 JSONBody 可能含凭据，不进入类型化视图或对照投影。
直接 GET 与集合复用有界读取器；sub_tasks 不递归，created_resources 按顺序返回通用 Entity，
旧 Field 方法签名不变。原 Resource 仍保留原始数据，但不执行 Payload、不轮询 monitor、
不修改任务。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 25 synthetic cases. It records
18 selected agreements, 2 cases rejected by both clients and
5 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_task_metadata.mbtx
```

留存的 Linux x86_64 报告覆盖 25 项合成用例。18 项选定观测一致，
2 项双方拒绝，5 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`missing`, `null`, `outside`, `percent_int32_overflow`, `percent_uint64_max`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
