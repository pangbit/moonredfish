# Typed Key reads / 类型化 Key 读取

Historical batch / 历史批次 13. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).

## Implemented call chain / 实际调用链

Before this batch there was no typed Key reader. `client.get_key(uri)` now performs the
existing bounded GET and calls `resource.key()`. The parser returns Key, KeyNVMeoF and SSHKey
(the native name for GoFish SSHType). It exposes all 13 domain properties in those three
structs: five Key properties including both nested models, five NVMe-oF properties and three
SSH properties. Direct parsing of an already fetched Resource performs no additional request.

此前只有通用 GET，没有 Key 类型化读取。现新增 get_key → get → Resource::key，返回 Key、
KeyNVMeoF、SSHKey，覆盖这三个结构的 13 个业务属性（含两个嵌套属性）。对已读 Resource
调用 key() 不再发请求。原账户的角色与证书导航复用原实现，本批未重做。

| Pinned GoFish API | Native API / 本库 API |
| --- | --- |
| GetKey | Client::get_key |
| Key.UnmarshalJSON, Key | Resource::key, Key |
| Key.KeyString / KeyType / UserDescription | key_string / key_type / user_description |
| Key.NVMeoF, KeyNVMeoF | nvmeof, KeyNVMeoF |
| KeyNVMeoF.HostKeyID / NQN / OEMSecurityProtocolType | host_key_id / nqn / oem_security_protocol_type |
| KeyNVMeoF.SecureHashAllowList / SecurityProtocolType | secure_hash_allow_list / security_protocol_type |
| Key.SSH, SSHType | ssh, SSHKey |
| SSHType.Comment / Fingerprint / RemoteServerHostName | comment / fingerprint / remote_server_host_name |

The pinned Key.v1_4_1 / 2023.3 code uses Go strings and structs, not KeyType-dependent
validation. Missing/null scalars therefore become empty strings; missing/null nested objects
become zero structs. Both nested models are decoded even when KeyType names the other format.
The hash slice retains order and duplicates; absent/null is nil (Field::Null), empty is
Value([]), and null members become empty strings. Unknown format/protocol/hash strings are
preserved. No key syntax, fingerprint, NQN, host-key association or algorithm is inferred or
verified. Resource.json retains the parsed original JSON, including nulls and OEM data.

按固定 GoFish 的实际结构解码：缺失/null 标量为空字符串，缺失/null 嵌套对象为零值结构，
无论 KeyType 如何，两个嵌套模型都解码。哈希列表保留顺序/重复；缺失/null 对应 nil，空数组
保留，null 成员为空字符串。未知字符串原样保留，不推断/验证密钥、指纹、NQN 或配对关系。
Resource.json 保留解析后原 JSON 与 OEM/null；不冒充 Go 原始字节接口。

KeyString is returned unchanged and may contain sensitive material, including NVMe-oF key
data. Callers own its handling. The adapters and reports use synthetic strings only; no live
example gains key traversal. Reading the record never installs or uses a key, contacts the
reported SSH host or changes authentication.

KeyString 原样返回，可能含 NVMe-oF 等敏感密钥材料，由调用方管理；对照只用合成字符串，
未增加实机示例扫描，不安装/使用密钥、不连接报告中的 SSH 主机、不改变认证。

## Direct observations / 实际观测

Each host ran actual native and GoFish clients through 15 loopback cases. Ten normal cases
cover SSH, NVMe-oF, unknown formats with both models, absent/null properties, null/empty nested
objects, list order/duplicates/null members and an advertised SSH type without an SSH object.
Four malformed fields reject on both sides (InvalidResponse versus Go json_type); a 403 GET
rejects on both sides. Thus 11 selected observations agree, four both reject, and none of
these selected projections is a known difference. This does not establish complete API parity.

两平台各运行实际两个客户端：10 项正常数据、4 项畸形拒绝、1 项 403；为 11 同观测、4 双方
拒绝。畸形错误仍为 InvalidResponse/json_type；该组没有已测投影差异不等于完整 API 一致。

The fixture asserts the exact ordered request list: manifest followed by one GET per URI,
plus GoFish's startup ServiceRoot GET. Requests to other paths or any non-GET fail. The
synthetic action target and reported host names are never followed. All 18 candidate item IDs,
exact served-body hashes and full observations are recorded. No DMTF implementation was run
and no defect exception is claimed. **Zero verified exceptions.**

夹具检查完整有序轨迹：清单后每个 URI 一次 GET，GoFish 另有启动服务根 GET；任何额外路径
或非 GET 均失败。动作 target 与报告主机不跟随。18 个候选编号、实际正文哈希和结果均记录；
未运行双 DMTF、不决定缺陷例外，**零个获准例外**。
