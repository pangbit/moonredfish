# Typed resource GETs and certificate reads / 类型化 GET 与证书读取

Historical batch / 历史批次 15. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented call chain / 实际调用链

Client::get_manager_account, get_role and get_certificate now call the existing GET once,
then the corresponding Resource decoder. They fetch only the supplied URI, without following
account, role, certificate, key, host or action links. Existing navigation functions keep
using those same decoders; this batch adds no alternative decoder or global mode.

新增三个直接类型化 GET，均复用 get → Resource 解析器，只读取传入 URI，不自动导航。
既有导航继续共用解析器，不增加另一套解码或全局模式。

| GoFish 0.27.0 API | Native API / 本库 API |
| --- | --- |
| GetManagerAccount | Client::get_manager_account |
| GetRole | Client::get_role |
| GetCertificate | Client::get_certificate |
| Certificate.SPDM, SPDM | Certificate.spdm, CertificateSPDM |
| SPDM.SlotID (`json:"SlotId"`) | CertificateSPDM.slot_id : Field[Int64] |

The existing Certificate.v1_11_0 / 2025.3 source uses strings, value structs and slices.
Selected Certificate strings and the eight CertificateIdentifier strings now use empty-string
defaults for absent/null values. The two certificate string slices and four identifier
slices use Null for nil, preserve empty arrays/order/duplicates, and turn null members into
empty strings. Issuer, Subject and the selected Status view always return Value zero structs
for absent/null data. Status covers State, Health and HealthRollup only; other resource families'
Health parsing is unchanged. Resource.json retains original presence/null/OEM data.

证书原有字符串及身份的八项字符串改用 Go 零值；证书两类列表和身份四类列表按 nil/空数组
及 null 字符串成员解码。Issuer、Subject 和选定 Status 在缺失/null 时均为 Value 零值结构。
Status 仅覆盖 State/Health/HealthRollup，其他资源族的 Health 不迁移。原始存在性保留在
Resource.json；嵌套零值结构的 json 是空对象。这是现有未发布 Field 语义的明确修正。

CertificateSPDM exposes the reported SlotId pointer. Absent/null is Null; present values
use the fixed 64-bit Go reference's exact signed Int64 wire decoding. The existing ActionInfo
integer/optional helpers moved to model_decode for these two real callers, with the decoding
algorithm unchanged and schema-neutral diagnostics. No 0–7 schema-range check or protocol
operation is added. Reported certificate strings, identities, dates and fingerprints are
not parsed, redacted, derived or verified; the caller owns their handling. No write-only
Password convenience field or live scanning example is added.

SPDM 只暴露报告的 SlotId，缺失/null 为 nil，按固定 64 位 Go 的整数指针读取。复用既有
ActionInfo 整数/可选值辅助函数，算法未改变，诊断文字去掉专用类型名；不额外校验 0–7
范围，不发 SPDM 请求。证书正文、身份、日期和指纹均不解析或验证，不安装、不生成密钥。

## Direct observations / 实际观测

The current MoonBit runner reuses all 30 batch-06 certificate inputs and their pinned Go
observations as fixed expectations. Existing navigation behavior has its original native
expectations; only certificate decode expectations move toward GoFish. Six full/missing/null
account/role inputs reuse batch-11 Go observations. Five SPDM shapes (absent, null, null slot,
0 and 7) and three HTTP failures complete the 44-case group. The clients actually execute all
GETs again; an old observation is an expectation, not a substitute for a current result.

复用 30 个原证书输入和固定 Go 预期，导航仍保留既有本库预期；再加入 6 个账户/角色输入、
5 个 SPDM 正常形态和 3 个 HTTP 错误。所有结果均由当前两个客户端实际执行，历史快照仅作
固定预期，不能代替本次运行。

Each host records **30 selected agreements, four both reject, ten known navigation differences**.
Both-reject classification requires both clients to fail with equal projected result values;
an error with partial Go items versus no native items remains a known difference. Malformed
certificate errors still use InvalidResponse versus Go json.UnmarshalTypeError.

两平台各为 30 项选定同观测、4 项双方拒绝、10 项已知导航差异。双方拒绝还要求投影结果相同；
Go 部分成功项目与本库仅报错的情况继续记为差异。畸形证书的错误表示仍不同。

| Earlier batch-06 observation | Current scoped result / 当前选定结果 |
| --- | --- |
| certificate_missing, certificate_null, identifiers_empty | Same selected zero-value projections / 零值投影相同 |
| key_usage_null_member, identifier_null_member | Same strings with empty null members / null 成员转空字符串，相同 |
| unselected_spdm_wrong_type (historic ID) | SPDM is now selected; both reject, error types still differ / 现已解码，双方拒绝，错误类型仍不同 |

The ten remaining certificate cases are service_inline_differs, locations_inline_differs,
located_duplicates, service_absent, locations_null, database_absent, boot_null, subjects_empty,
database_denied_member and subjects_invalid_later_path. The previous Key collection repair
does not automatically migrate certificate collections. Exact per-case account/page prefixes
and GET multisets (including duplicate counts) are asserted. Go member scheduling may vary;
actual sequences are retained. Any extra path or non-GET request fails. Synthetic certificate
action targets and hosts are not followed; /outside is served only for the existing Go path gap.

十项证书导航差异逐项保留；Key 集合的修复不自动迁移证书集合。夹具检查每项分页/账户前缀
和完整 GET 多重集，保存实际轨迹；Go 成员请求调度不当作相同。额外路径或非 GET 均失败。
