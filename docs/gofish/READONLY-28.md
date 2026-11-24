# Certificate service and enrollment reads / 证书服务与登记读取

Historical batch / 历史批次 28. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The baseline is GoFish v0.27.0 at commit `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Typed read models / 类型化读取模型

The batch adds three public resource views while retaining each original `Resource`:

| View / 视图 | Selected read contract / 选定读取契约 |
| --- | --- |
| CertificateService | OData context/type, OEM and AutomaticCertificateEnrollment with CertificatesSupported, EnrollmentTypes and ServiceEnabled |
| CertificateLocations | OData context/type and OEM |
| CertificateEnrollment | Enabled, EnrollmentType, three EnrollmentState values, OData context/type, OEM, RenewBeforeExpiryDays, ServerURI and VerifyCertificate |

Scalar strings and booleans follow Go empty/false defaults. Missing or null nested objects
use zero structs. String arrays retain nil versus empty, order, duplicates and null members
as empty strings. OEM uses the existing Field[Json] representation. Renewal days map Go
`*uint` to nullable `UInt64`; zero and the selected 64-bit maximum are preserved using exact
wire-number parsing. ServerURI is reported metadata and is never contacted by these APIs.

The eleven constants cover Http01/Dns01 challenges, ACME/SCEP/OEM protocols,
Renew/UpdateAcmeEmail operations and Success/Failed/InProgress/Unknown statuses. Unknown
wire strings remain unchanged. ACME/CSR/SCEP configuration and secret values are not exposed.
RawData remains available through `view.resource.raw_data()` for independently fetched
resources; caller-created and inline resources return empty bytes.

三个视图保留原 Resource。标量、嵌套零值和字符串数组遵循既有 GoFish 默认值与 nil 契约；
OEM 使用 Field[Json]。RenewBeforeExpiryDays 以可空 UInt64 精确保留显式 0 和选定的 64 位上限。
ServerURI 仅作元数据，不会被访问。11 个常量覆盖挑战、协议和最近操作状态；未知字符串不变。
ACME/CSR/SCEP 配置及秘密值不进入类型化视图。独立 GET 的原始字节经 resource.raw_data()
保留，调用方构造和内联资源为空字节。

## Direct, collection and navigation calls / 直接、集合与导航调用

- `client.get_certificate_service(uri)`, `get_certificate_locations(uri)` and
  `get_certificate_enrollment(uri)` use the existing total-byte budget, operation deadline,
  path and transport restrictions.
- `list_referenced_certificate_services(uri)`, `list_referenced_certificate_locations(uri)`
  and `list_referenced_certificate_enrollments(uri)` return the existing TypedCollection,
  including `.items` and `.failures`.
- `service.certificate_locations(client)`, `service.certificate_enrollments(client)` and
  `service.enrollment_ca_certificates(client)` use ResolvedLink. Inline Id-bearing content
  is consumed once per owner field before URI fallback; empty links return Null without GET.
  The latter two return one resource, matching the pinned implementation rather than
  inferring a collection from plural names.
- `locations.certificates(client)` and `enrollment.ca_certificates(client)` use ordered
  typed link reads with duplicate retention and partial per-URI failures.
- `enrollment.enrolled_certificate(client)` and
  `enrollment.enrolled_certificate_location(client)` return one Certificate or Null. These
  are ordinary Link reads: inline fields do not replace the advertised GET.

Existing generic `client.certificate_service(root)` and
`client.certificate_locations(resource)` signatures are unchanged. Callers can decode the
returned Resource into the new typed views. No update, enrollment, GenerateCSR,
ReplaceCertificate, key installation or enrollment-server operation is introduced.

直接 GET 保留字节、期限、路径及传输限制；三个集合入口返回 items/failures。三条服务链接
按字段独立消费一次内联内容，空链接零请求；后两者按固定实现返回单资源。位置与登记 CA
数组保留顺序、重复及部分失败，两个 enrolled 链接始终按 URI 读取，不使用链接内联字段。
旧通用导航签名不变。未实现任何更新、登记、GenerateCSR、替换或密钥安装操作。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 49 synthetic cases. It records
41 selected agreements, 5 cases rejected by both clients and
3 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_certificate_service.mbtx
```

留存的 Linux x86_64 报告覆盖 49 项合成用例。41 项选定观测一致，
5 项双方拒绝，3 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`service_outside`, `locations_outside`, `enrollment_outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
