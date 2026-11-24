# Unsupported ActionInfo discovery / 不支持的动作元数据发现

Historical batch / 历史批次 12. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented behavior / 实际实现

The three pinned getters ComputerSystem.ResetActionInfo, Manager.ResetActionInfo and
VirtualMedia.InsertMediaActionInfo return an unsupported error when their decoded annotation
is empty. Their Go string fields decode absent/null annotations to that same empty string.
Client::action_info now raises the distinct RedfishError::ActionInfoNotSupported for a
missing/null/empty annotation, including an absent/null Actions or selected action object.
There is no metadata GET in these cases. Other selected wrong types still fail decoding.

GoFish 三个已对照 getter 在注解为空时返回不支持错误，缺失/null 字符串也解码为空。
当前 Client::action_info 对注解缺失/null/空字符串，以及相应 Actions/动作对象缺失或 null，
统一抛 ActionInfoNotSupported，不请求元数据；其他选定属性的错误类型仍报解码错误。

Valid annotations still return Field::Value(ActionInfo), within the existing path/body/time
limits. The public Field return type is retained, but absence no longer returns Missing/Null.
An annotation-only object does not require target. The reader neither follows target nor
chooses another action. This changes observable behavior in unreleased code. Only the three
unambiguous GoFish getters are mapped here; EjectMediaActionInfo remains unmapped.

有效注解继续返回 Value(ActionInfo)，复用已有路径/正文/时间限制。Field 外形保留，缺失
改为专用错误，不再返回 Missing/Null；仅有注解、没有 target 的对象也能读取元数据。
不读取 target、不替换动作；这是未发布 API 的行为迁移，不映射 EjectMediaActionInfo。

## Closed observations / 已关闭的选定观测

| Original batch-11 case | Previous native versus GoFish | Current two-client observation |
| --- | --- | --- |
| system_info_missing | Missing versus unsupported | unsupported, no metadata GET |
| manager_info_null | Null versus unsupported | unsupported, no metadata GET |
| insert_info_empty | InvalidPath versus unsupported; both reject | unsupported, no metadata GET |

原三项为缺失/null/空字符串的返回或错误分类差异，现两端选定观测均为“不支持且无元数据
GET”。其中空字符串原属双方拒绝但错误分类不同，不能把它误计为先前的 known_difference。

Six new cases complete missing/null/empty coverage across all three getters. Four cases
cover absent/null Actions/action objects or an absent annotation. Three successful cases
check valid annotations without target, and three selected wrong-type cases confirm rejection.
These 16 additions test the implemented discovery group; they do not establish full owner-model
decoding, literal error-message parity or complete resource-family equivalence.

新增六项补齐三个 getter 的缺失/null/空字符串组合，四项检查父层与注解缺失/null，三项
读取无 target 的有效注解，三项验证选定层级的错误类型拒绝。该组共新增 16 场景，不据此
宣称完整拥有者模型、错误文本或资源族一致。

## Evidence and remaining gaps / 证据与保留差异

Both actual clients ran in each host report. Each has 63 cases: 50 same selected observations,
12 both reject and one known difference. Outputs, request traces, exact fixture hashes,
reference/base commits, source hashes and item IDs are recorded. Comparison labels use the
adapters' selected error categories; the native suberror is not Go's error string type.

两平台均实际运行两个客户端，各 63 场景为 50 同观测、12 双方拒绝、1 差异；记录实际
输出、请求轨迹、夹具/源码哈希、固定参考/基准提交和条目编号。错误对齐限于适配器选定
分类，MoonBit 错误类型并不等于 Go 的错误字符串。

manager_info_unsafe remains different: native rejects /outside with InvalidPath and no
metadata GET, while GoFish fetches that same-host path and succeeds. The 12 malformed-value
cases retain InvalidResponse versus Go json_type errors. The eight account gaps recorded
in batches 10/11 are a different set and are untouched by this batch. Incomplete families,
raw/API representation and untested behavior remain gaps. Totals stay **499 P / 11,081 U / 0 V**.

唯一已测路径差异仍为 /outside：本库 InvalidPath 且无元数据 GET，GoFish 同主机 GET
成功。12 项双方拒绝仍有 InvalidResponse/json_type 分类差异。账户八项是另一组保留
差异，本批未处理；完整族、原文/API 表示及未测行为继续有缺口，候选计数不变。

This ordinary GoFish alignment claims no defect exception. Neither DMTF implementation was
run; the separate PCIe/Task numeric and EjectMedia candidates still fail the required dual
official-evidence gate. **Zero verified exceptions.**

本批普通行为对齐不涉及缺陷例外；未运行双 DMTF，数值与 EjectMedia 的双官方覆盖缺口
保持未决，**零个获准例外**。
