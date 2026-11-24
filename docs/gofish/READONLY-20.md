# Certificate link-array reads / 证书链接数组读取

Historical batch / 历史批次 20. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Fixed call group / 固定调用组

| GoFish 0.27.0 entry | MoonBit entry | Source |
| --- | --- | --- |
| CertificateLocations.Certificates() | Client::certificate_location_certificates(locations) | Links.Certificates |
| Certificate.Subjects() | Client::certificate_subjects(certificate.resource) | Links.Subjects |

Both fixed owners decode schemas.Links, convert each Link to a string and call
GetObjects[Certificate]. entity.go:576 returns nil for no URIs, fetches every occurrence,
then emits successful objects in input order and stores failures by URI in CollectionError.
Duplicate successes remain duplicated; duplicate failed URIs have one map entry. Link prefers
nonempty @odata.id, otherwise href. Fields such as Id or CertificateString inside a link do
not provide inline objects: a usable URI is still fetched. Subjects in returned certificates
are not recursively followed. This differs from GetCollectionObjects' inline-member handling.

The implementation reuses the existing bounded resource reader and typed collection GET/error
accumulation. Only the shared typed GET step is extracted; the existing page/inline collection
algorithm is retained. URI arrays use the same Certificate parser and TypedCollection result,
without deduplication or an upfront all-path validation pass. Each failed URI is caught so
later valid objects can still succeed. Existing path/member/byte/time limits remain; complete
limit/error compatibility is not claimed. Global member-limit or operation-timeout failures
use the empty-string failure key because no collection URI exists; that local convention has
no validated GoFish equivalent and is outside this batch's agreements.

固定两入口经 Links/Link 后调用 GetObjects，每次出现的 URI 都 GET，输出成功项按输入
顺序保留重复，失败按 URI 收集；同一失败 URI 的映射合并。Link 中的内联业务字段不替代
GET，返回证书的 Subjects 不递归。实现复用现有 GET、解析与失败累积，集合页及内联逻辑
保留；移除数组去重和预先校验全部路径所造成的整批失败。路径和资源限额差异仍未闭合，
无集合 URI 时全局限额/超时用空字符串失败键，此约定未验证与 GoFish 一致。

## Public migration / 公开接口迁移

The two unreleased methods change from Field[Array[Certificate]] to
TypedCollection[Certificate]. Callers read .items and .failures. Missing/null Links, a
missing/null selected array and an empty array now all yield Null items (Go nil) with no
failures or member GETs. No Missing item state is returned. A nonempty array with no successful
reads also yields Null items, accompanied by its URI failures. Original parsed presence stays
in owner.json. Successful items do not imply that the complete operation succeeded.

```mbt nocheck
let result = client.certificate_location_certificates(locations)
// or client.certificate_subjects(certificate.resource)
match result.items {
  Value(items) => ignore(items.length())
  Null | Missing => ()
}
ignore(result.failures) // inspect errors even when items is Value
```

The compiled API example covers both signatures and result fields. All four pre-existing
calls in the certificate and resource-read adapters are migrated. Their legacy projections
retain the old outer shape but now preserve partial items and a collection failure flag.
The new adapter separately exposes the failure URI/category map. Other link-array readers
retain their current contracts. certificates(owner), boot_certificates(system), location and
subject arrays, and VirtualMedia.ClientCertificates remain distinct navigation sources.

两个未发布入口由 Field 数组改为 TypedCollection[Certificate]，调用方读取 .items 并
检查 .failures。缺失/null/空列表均为 Null；全失败也为 Null，但有 URI 失败。原始存在性
查看 owner.json。四处旧调用完整迁移，编译示例覆盖新签名。旧投影保留外层形态并携带
部分成功及集合失败标记，新适配器另观察完整 URI/类别映射。其他链接数组不据此改契约。

## Direct observations / 直接观测

Each actual Go method has fourteen cases: missing/null Links, missing/null array, empty
array, ordered duplicates, href, empty @odata.id with href, inline fields requiring GET,
mixed success/HTTP failure, all failed, duplicate failed URI, nonrecursive navigation and
a non-Redfish path. Decoy collection/other-array links verify source selection. Synthetic
returned strings, fingerprints, usages and SPDM slots verify the fetched object projection.

Both hosts record **28 cases: 26 same selected observations and two retained path differences**.
The six ordinary HTTP-failure cases per host compare both partial items and the exact failure
URI/category map, including duplicate failures. Owner GETs precede member requests. MoonBit
members are asserted in sequential order; GoFish members are checked by multiplicity and
their actual concurrent order is retained. Returned success order is asserted exactly.
These observations establish neither complete errors nor scheduling/concurrency parity.

| Earlier observation | Current result |
| --- | --- |
| located_duplicates | Two GETs and two ordered results, matching GoFish; closed selected observation |
| subjects_empty | Null items, no failure/member GET, matching Go nil; closed selected observation |
| subjects_invalid_later_path | C0 now survives alongside /outside failure; path difference remains |

The affected 44-case group reuses all thirty historic certificate inputs plus the existing
account/role/default/SPDM cases: **39 same / 4 both reject / 1 known difference** per host.
The four both-reject cases retain different error representations. The existing 52 owner/Boot
cases also pass per host after sharing the typed GET helper. No whole-account or whole-media
suite is rerun; the two original account navigation differences remain.

双平台新组均为 28 项：26 同观测、2 路径差异。六个普通 HTTP 失败案例直接校验部分
成功与 URI/类别映射；重复成功 GET 和输出保留，重复失败请求保留而映射合并。owner
先读取，MoonBit 成员串行精确校验，Go 成员校验次数并保存实际顺序，不冒称并发一致。
旧三项中关闭位置重复和空主体，后续越界路径仅补保留 C0，仍未闭合。44 项回归为
39/4/1，52 项 owner/Boot 回归相同；不扩称账户或虚拟介质全套已验。
