# Non-secret ACME and CSR metadata / 非秘密 ACME 与 CSR 元数据

Historical batch / 历史批次 29. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Selected model completion / 选定模型补全

`CertificateEnrollment.acme` now reads all three non-secret fields from the pinned
ACMEConfiguration: ChallengeType, EABKeyID and Email. EABKeyID is only an identifier; EABKey
is not exposed. `CertificateEnrollment.csr_parameters` reads 17 non-secret CSRParameters:

- AlternativeNames and KeyUsage retain nil versus empty arrays, order, duplicates and null
  members as empty strings.
- KeyBitLength maps Go `*int` to nullable `Int64`, using exact wire-number parsing.
- City, CommonName, ContactPerson, Country, Email, GivenName, Initials, KeyCurveID,
  KeyPairAlgorithm, Organization, OrganizationalUnit, State, Surname and UnstructuredName
  use Go empty-string defaults.

Missing or null ACME/CSR objects become zero structs. Unknown challenge, algorithm and usage
strings remain unchanged. ChallengePassword and the SCEP configuration, whose only pinned
field is ChallengePassword, remain unmapped. No CSR is generated or submitted and no ACME or
SCEP server is contacted.

ACME 三项非秘密字段及 CSR 十七项非秘密字段已进入现有 CertificateEnrollment 视图。
EABKeyID 仅为标识，不读取 EABKey；ChallengePassword 和仅含该秘密字段的 SCEP 配置保持未映射。
缺失/null 嵌套对象为零结构，字符串数组保留 nil、空数组、顺序、重复及 null 成员空串，
未知枚举字符串不变。KeyBitLength 使用可空 Int64 和精确数值解析。本批不生成或提交 CSR，
也不访问 ACME/SCEP 服务器。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 60 synthetic cases. It records
47 selected agreements, 10 cases rejected by both clients and
3 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_certificate_service.mbtx
```

留存的 Linux x86_64 报告覆盖 60 项合成用例。47 项选定观测一致，
10 项双方拒绝，3 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`service_outside`, `locations_outside`, `enrollment_outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
