///|
async test "the same NVMe namespace identifier text remains scoped to each owning volume" {
  let a = "/redfish/v1/StorageServices/site/Volumes/B"
  let b = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        a,
        {
          "NVMeNamespaceProperties": {
            "NamespaceId": "0x0000000A",
            "NamespaceType": "Block",
            "Type": "KeyValue",
            "NVMeVersion": "2.0c",
            "IsShareable": false,
          },
          "Links": { "Controllers": [{ "@odata.id": a + "/unrequested-controller" }] },
        },
      ),
      (
        b,
        {
          "NVMeNamespaceProperties": {
            "NamespaceId": "0x0000000A",
            "NamespaceType": "ZNS",
            "NVMeVersion": null,
            "IsShareable": true,
          },
        },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  let v1 = client.get(a).volume()
  let v2 = client.get(b).volume()
  guard v1.nvme_namespace_info() is Value(x) &&
    v2.nvme_namespace_info() is Value(y) else {
    fail("expected two scoped namespace observations")
  }
  assert_eq([v1.resource.uri, v2.resource.uri], [a, b])
  assert_eq([x.namespace_id.value(), y.namespace_id.value()], [
    Some("0x0000000A"), Some("0x0000000A"),
  ])
  assert_eq([x.namespace_type.value(), y.namespace_type.value()], [Some("Block"), Some("ZNS")])
  assert_eq(x.legacy_type.value(), Some("KeyValue"))
  assert_eq(x.nvme_version.value(), Some("2.0c"))
  assert_eq([x.is_shareable.value(), y.is_shareable.value()], [Some(false), Some(true)])
  assert_true(y.nvme_version is Null && y.legacy_type is Missing)
  assert_eq(seen, [a, b])
}

///|
test "legacy namespace type and null capability never supply a modern observation" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let missing = parse_resource(uri, { "NamespaceType": "Block" }).volume()
  let unset = parse_resource(uri, { "NVMeNamespaceProperties": null }).volume()
  let legacy = parse_resource(uri, {
    "NVMeNamespaceProperties": { "Type": "KeyValue", "IsShareable": null },
  }).volume()
  assert_true(missing.nvme_namespace_info() is Missing)
  assert_true(unset.nvme_namespace_info() is Null)
  guard legacy.nvme_namespace_info() is Value(info) else {
    fail("expected the reported inline namespace object")
  }
  assert_true(info.namespace_type is Missing && info.namespace_id is Missing)
  assert_eq(info.legacy_type.value(), Some("KeyValue"))
  assert_true(info.is_shareable is Null)
}
