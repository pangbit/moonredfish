# ActionInfo defaults and Double boundaries / 动作元数据默认值与 Double 边界

Historical batch / 历史批次 11. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented behavior / 实际实现

ActionInfo parameters now use the same Go scalar and string-slice decoding helpers as
account/role views: absent/null strings and booleans produce Value("") / Value(false);
absent/null string slices produce Null (Go nil); explicit empty arrays remain Value([]);
null string elements produce empty strings. Missing/null Parameters also becomes Null.
A null member of Parameters becomes a zero-valued parameter, matching Go's struct slice.
The original parameter JSON, including a null member, remains in ActionInfoParameter.json.
Other wrong member types still fail.

动作参数复用账户/角色的 Go 零值与字符串列表解码：缺失/null 标量返回空字符串或 false；
缺失/null 列表映射 Null（nil），空数组仍为 Value([])，字符串 null 成员转为空字符串。
Parameters 缺失/null 映射 nil，数组中的 null 参数按零值结构处理；参数原始 JSON 仍保留
其 null。其他错误类型仍拒绝。这是未发布 Field API 的可观察行为迁移。

The first-match query returns the selected parameter's nil slice instead of retaining
Missing versus Null; it does not fall back to later parameters. Name/type selection and
ParameterNotFound are unchanged. Numeric pointer decoding is unchanged by this batch.

首次匹配查询返回该参数的 nil 列表，不再区分缺失/null，也不回退到后续参数。名称/类型
选择与 ParameterNotFound 保持既有行为；本批未改变数值指针解析。

## Closed observations / 已关闭的选定观测

These are the exact batch-10 case IDs. Agreement is limited to the report projection,
not every public GoFish behavior, serialization or malformed-input error representation.

下表逐项对应批次 10，关闭范围仅为报告内的选定观测，不覆盖全部 API、序列化或错误表示。

| Case ID | Before / 原行为 | Current / 当前两端 |
| --- | --- | --- |
| parameters_missing | Missing versus nil | nil |
| parameters_null | Null versus nil | nil |
| parameter_empty | Missing selected fields versus Go defaults | Empty strings/false and nil slices/pointers / 零值与 nil |
| parameter_null_fields | Null selected fields versus Go defaults | Empty strings/false and nil slices/pointers / 零值与 nil |
| parameter_null_element | Native rejection versus Go zero struct | Zero-valued parameter / 零值参数 |
| allowable_null_element | Native rejection versus Go [""] | [""] |
| query_first_values_missing | Missing versus nil | nil from the first match / 首次匹配 nil |
| query_first_values_null | Null versus nil | nil from the first match / 首次匹配 nil |

Three new focused cases also check null members in both other string slices, rejection of
a scalar parameter member, and a null parameter matching an empty query name and returning nil.

另加三项定向验证：其余两个字符串列表的 null 成员、标量参数成员拒绝，以及 null 参数
匹配空查询名称并返回 nil。

## Double boundary observations / Double 边界观测

Both comparison adapters now record the decoded IEEE-754 bits as an unsigned decimal
string, in addition to the numeric value. This detects signed zero and subnormal loss
that ordinary JSON/Python numeric equality would miss. Boundary requests contain the
exact valid JSON number tokens shown below; their case input is stored as the full wire
JSON string and their fixture hash covers those exact bytes.

两端适配器除数值外，还记录 IEEE-754 位值的无符号十进制字符串，避免普通数值比较掩盖
负零或次正规数丢失。边界请求采用下列确切 JSON 数字拼写；报告 input 保存完整线上
JSON 字符串，夹具哈希覆盖对应字节。

| Cases | Exact tokens / 确切数字 | Actual GoFish and native result / 实测两端 |
| --- | --- | --- |
| double_fraction | 0.125, -0.25 | Same value and bits / 数值与位值相同 |
| double_finite_limits | ±1.7976931348623157e308 | Largest finite magnitudes; same bits / 最大有限幅值相同 |
| double_normal_minima | ±2.2250738585072014e-308 | Minimum normal magnitudes; same bits / 最小正规幅值相同 |
| double_subnormal_minima | ±4.9406564584124654e-324 | Minimum subnormal magnitudes; same bits / 最小次正规幅值相同 |
| double_underflow | 2e-324, -2e-324 | +0 / -0; sign bits retained / 下溢且保留零的符号 |
| double_zero_sign | 0, -0 | +0 / -0; sign bits retained / 保留零的符号 |
| double_positive_overflow | 1.7976931348623159e308 | Both reject; InvalidResponse versus json_type / 双方拒绝，分类不同 |
| double_negative_overflow | -1.7976931348623159e308 | Both reject; InvalidResponse versus json_type / 双方拒绝，分类不同 |

The eight Double cases first ran before the model repair: six agreed selected observations
and two both-reject cases. No numeric decoder defect was found and no numeric fix followed.
They ran again in the final changed-model comparison. These are normal GoFish comparisons;
neither DMTF reference was run, and they establish no exception for the separate PCIe/Task
numeric or EjectMedia candidates. **Zero verified exceptions; the two-DMTF gate is unchanged.**

八项 Double 场景先在模型修复前运行，六项同观测、两项双方拒绝，未发现需修复的数值
解析缺陷；修复后纳入最终对照。未运行双 DMTF，不由这些正常对照推导 PCIe/Task 数值
或 EjectMedia 候选例外；**零个已核实例外，双官方条件不变**。
