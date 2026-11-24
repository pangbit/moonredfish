# VirtualMedia metadata and certificate navigation / VirtualMedia 元数据与证书导航

Historical batch / 历史批次 38. See the [comparison summary and reproduction commands](PUBLIC-EVIDENCE.md).
The pinned reference remains GoFish v0.27.0 at `4cc897fb5c172996e8f34a31a5d1012b45a287a7`.

## Read contract / 读取契约

`resource.virtual_media()` now includes ODataContext, ODataType and OEM while retaining
Entity and independently fetched raw bytes through Resource. Five string aliases cover the
complete enum domain:

| Type / 类型 | Constants / 常量 |
| --- | --- |
| ConnectedVia | NotConnected, URI, Applet, Oem |
| EjectPolicy | OnPowerOff, Session, Timed, AfterUse, Persistent |
| VirtualMediaType | CD, Floppy, USBStick, DVD |
| TransferMethod | Stream, Upload |
| VirtualMediaTransferProtocolType | CIFS, FTP, SFTP, HTTP, HTTPS, NFS, SCP, TFTP, OEM |

ConnectedVia, EjectPolicy, MediaType(s), TransferMethod and TransferProtocolType use their
declared aliases. Nil versus empty media lists, order, duplicates, null members as empty strings
and unknown values remain unchanged. Password and InsertMedia parameters are not mapped.

`media.certificates(client)` and `media.client_certificates(client)` expose the existing bounded
server/client certificate collections through typed methods. They retain nil links, href,
pagination, inline members, duplicates and partial per-URI failures. Image URIs are never
requested, no action is invoked, and VerifyCertificate remains only the service's reported flag.

VirtualMedia 已补全 OData/OEM、Entity 和独立响应原始字节，五个枚举类型及全部 24 个常量。
介质类型列表保持 nil、空数组、顺序、重复和 null 成员空串，未知字符串不变。Password 和
InsertMedia 参数未映射。类型化服务器/客户端证书导航复用既有集合读取器，Image URI 不会
被访问，不执行动作；VerifyCertificate 仅为服务端报告值。

## Recorded comparison / 历史对照

The archived Linux x86_64 report covers 20 synthetic cases. It records
17 selected agreements, 2 cases rejected by both clients and
1 differences. Reproduce the current fixture comparison from the checkout root.

```sh
moon run tools/test_virtual_media_metadata.mbtx
```

留存的 Linux x86_64 报告覆盖 20 项合成用例。17 项选定观测一致，
2 项双方拒绝，1 项有差异。可从仓库根目录运行上述脚本复现当前夹具。

Recorded difference cases / 已记录差异用例

`outside`.

See the [public comparison summary](PUBLIC-EVIDENCE.md) and the
[mapping matrix](MATRIX.md) for the full recorded scope.
