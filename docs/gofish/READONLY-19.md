# Certificate owner and Boot collections / 证书 owner 与 Boot 集合

Historical batch / 历史批次 19. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented call group / 实际调用组

| Fixed GoFish entry | Existing MoonBit entry | Reference relationship |
| --- | --- | --- |
| ComputerSystem.Certificates | Client::certificates(system) | top-level Certificates Link |
| SecureBootDatabase.Certificates | Client::certificates(database) | top-level Certificates Link |
| ManagerAccount.Certificates | Client::certificates(account) | top-level Certificates Link |
| VirtualMedia.Certificates | Client::certificates(media) | server Certificates Link |
| Boot.Certificates(client) | Client::boot_certificates(system) | nested Boot.Certificates Link |

Each fixed owner decodes the selected field as schemas.Link, then calls
GetCollectionObjects[Certificate]. Boot is a value struct: absent/null Boot is its zero value.
The two MoonBit entries now select the same source and call the existing
list_referenced_certificates reader. No parallel collection engine or global mode is added.
schemas.Link selects a nonempty @odata.id, otherwise href; an empty @odata.id therefore permits
href, unlike the singleton ResolvedLink rule. Missing/null/empty links yield nil without a GET.
Boot reads only the nested link; top-level Certificates and VirtualMedia.ClientCertificates
remain separate sources. Other owner families are not mapped by inference from similar names.

Collection pages are gathered before member resolution. Result items preserve service order
and duplicates. Id-bearing inline members need no GET, including inline members without a URI;
null/hollow members produce no item. Empty results use nil. Successful items survive failed
members and later-page failure. Member failures use the failed member URI; page failures use
the original collection URI, as in the fixed reference. Selected HTTP errors compare equally;
the complete error types, bodies, messages and aggregation API remain incomplete.

五个固定入口都将 Link 交给同一类型化集合流程。两个 MoonBit 方法复用已有读取器，
按正确来源读取，保留 nil、顺序、重复、内联及成功项与逐 URI 失败。页失败归属初始
集合 URI，成员失败归属成员 URI；空/缺失 Boot 按零值处理。集合 Link 的空 @odata.id
允许回退 href，与单链接规则不同。没有据相似名称扩张其他 owner 映射或新增全局模式。

## Return contract and migration / 返回契约与迁移

Both unreleased methods change from Field[Array[Certificate]] to
TypedCollection[Certificate]. Inspect result.items for Null (Go nil) or Value(items), and
inspect result.failures even when some items succeeded. No Missing item state is produced.
A missing/null Boot or link and an empty collection now yield Null items with no failures.
Original JSON presence remains available in owner.json. A caller must not interpret successful
items as proof that the whole navigation succeeded.

```mbt nocheck
let result = client.certificates(owner) // or client.boot_certificates(system)
match result.items {
  Value(items) => ignore(items.length())
  Null | Missing => ()
}
ignore(result.failures)
```

The compiled doc example checks both methods and fields. All six pre-existing call sites in
the account, certificate, resource-read and virtual-media comparison adapters are migrated.
Legacy projections preserve their item/error shape and collection error flag; the new adapter
observes both items and per-URI failures. CertificateLocations.Certificates,
Certificate.Subjects and VirtualMedia.ClientCertificates retain their separate Field contracts.

两个未发布入口由 Field 数组改为 TypedCollection[Certificate]。调用方读取 .items，
并检查 .failures；部分成功时两个字段都重要，不再直接匹配方法的 Field 返回值。
原始存在性看 owner.json。仓内六处旧调用完整迁移，编译示例覆盖新签名及两个字段。
旧投影保留原外层形态和集合失败标记，新适配器读取完整的项与 URI 失败；位置、主体
链接数组和 VirtualMedia.ClientCertificates 的独立契约未迁移。
