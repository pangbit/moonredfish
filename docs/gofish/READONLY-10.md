# Account and ActionInfo repairs / 账户与动作元数据修复

Historical batch / 历史批次 10. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented behavior / 实际代码

`Resource::manager_account()` and `Resource::role()` now decode scalar strings/booleans with
the Go zero value for absent or null input: Value("") or Value(false). Absent/null string
slices become Field::Null (Go nil); explicit empty arrays remain Value([]). Null string
elements become empty strings, as in Go encoding/json. Other wrong types still fail. The
Field wrapper remains; raw absent/null presence is available through Resource.json rather
than the defaulted field. These changes are observable API behavior changes to unreleased code.

账户/角色标量缺失/null 返回 Go 零值；字符串列表缺失/null 映射 Null（nil），空数组仍为
Value([])，null 成员转为空字符串。其他错误类型仍拒绝。Field 外形保留，原始三态须查
Resource.json；这是未发布 API 的可观察行为迁移，其余模型未因此自动迁移。

ManagerAccount now exposes MFABypass with BypassTypes and nested parsed JSON. Absent/null
MFABypass acts as a zero-valued Go struct; a malformed non-object or wrong list type fails.
Reading bypass metadata does not change an account or authentication policy. This does
not complete Password/SNMP, full service/provider/privilege registry or other account fields.

新增 MFABypass 视图，缺失/null 按零值结构处理；非对象或错误列表类型报错。只读取报告，
不配置、绕过 MFA 或修改账户；Password/SNMP、完整服务/认证源等仍有缺口。

ActionInfoParameter adds ArraySizeMaximum/Minimum as Field[Int64] and MaximumValue/MinimumValue
as Field[Double]. Missing/null pointers both become Null (Go nil). Integer wire spelling is
parsed exactly before conversion, including the signed 64-bit limits; 1.0, 1e3 and overflow
are rejected for the fixed 64-bit Go *int reference. Caller-created JSON without a retained
number spelling cannot recover lost precision. The comparison adapter serializes Int64 as
an exact JSON number, without the standard Int64-to-JSON string representation or rounding.
The helper describes reported bounds; it does not enforce bounds on another parameter.

动作参数四个数值字段已类型化：大小边界为精确 Int64，数值上下限为 Double；指针缺失/
null 均映射 Null。按固定 64 位 Go 的整数拼写及范围解码，拒绝小数、指数和溢出。
调用方已丢失数字原文时不能恢复精度。适配器输出精确 JSON 数字，报告值不用于校验其他参数。

ActionInfo::param_values now raises the distinct ParameterNotFound error on no match,
instead of classifying it as a malformed response. First-match/type/wildcard selection and
the returned AllowableValues presence are otherwise unchanged. The EjectMediaActionInfo
selector is not implemented or mapped by this batch.

查询未匹配时新增 ParameterNotFound，避免与畸形响应混为一类；匹配算法和允许值存在性
保持原行为。弹出 ActionInfo 选择器仍未实现/映射，不把当前变更当成官方缺陷例外。

## Original 15 differences / 原 15 项逐项归类

The following status compares original batch 09 cases, not merely the new test totals.
“Selected observation agrees” is limited to the recorded projection; wrong-type error
categories and unrelated public fields/methods remain outside that agreement.

以下针对原批次 09 的 15 项，逐项说明修复范围；选定观测一致不覆盖其他字段或方法。

| Original case ID | Category / 类别 | Current result / 当前结果 |
| --- | --- | --- |
| account_missing | Scalar defaults / 标量默认值 | Selected values agree: empty strings/false, nil lists / 选定值一致 |
| account_null | Scalar null / 标量空值 | Selected values agree with Go zero values / 选定值一致 |
| role_missing | Scalar defaults / 标量默认值 | Selected values agree / 选定值一致 |
| role_null | Scalar null / 标量空值 | Selected values agree / 选定值一致 |
| account_null_member | String-slice element / 字符串成员 | Both return [""] / 两端相同 |
| role_null_member | String-slice element / 字符串成员 | Both return [""] / 两端相同 |
| unselected_mfa_wrong_type | Model validation / 模型校验 | Both now reject; native InvalidResponse versus Go json_type remains / 拒绝行为修复，错误分类仍不同 |
| service_inline_differs | Inline resolution / 内嵌解析 | Open: native GET versus Go inline data / 未修复 |
| service_absent | Missing link / 缺失链接 | Open: Missing versus nil / 未修复 |
| roles_null | Null link / 空链接 | Open: Null versus nil / 未修复 |
| role_link_absent | Missing link / 缺失链接 | Open: Missing versus nil / 未修复 |
| accounts_empty | Empty collection / 空集合 | Open: Value([]) versus nil / 未修复 |
| accounts_duplicates | Collection duplicates / 重复 | Open: native deduplication versus Go duplicates / 未修复 |
| accounts_partial_failure | Result and error / 部分结果 | Open: native throws without items; Go returns A0+CollectionError / 未修复 |
| unsafe_role_link | Path range / 路径范围 | Open: native rejects /outside; Go fetches same-host path / 未修复 |

Six selected observations now agree; one acceptance error was corrected but still differs
in error representation; eight original cases remain different. No retained difference is
registered as an approved exception. Suspected numeric/ActionInfo defects still require the
[user-approved two-reference gate](EXCEPTIONS.md); the existing generic/source evidence does
not satisfy it. Neither official reference was rerun in this batch.

原 15 项为六项选定观测一致、一项拒绝行为修复但分类不同、八项保留。未把保留差异登记为
例外，未新增双官方运行证据；原数值/ActionInfo 覆盖缺口继续未决。
