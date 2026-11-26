///|
async test "a saved volume lists only its own connection records in order" {
  let uri = "/redfish/v1/Storage/array/Disks/73"
  let site = "/redfish/v1/StorageServices/site"
  let base = site + "/RecordedPaths/"
  let first = base + "C2"
  let missing = base + "volume-record-missing"
  let last = base + "C7"
  let target = site + "/PortSets/G7"
  let link = fn(p : String) -> Json { { "@odata.id": Json::string(p) } }
  let saved = Client::from_inventory(
    Map([
      (uri, { "Connections": [link(first), link(missing), link(last)] }),
      (first, { "Id": "C2", "Name": "Archive path" }),
      (
        last,
        {
          "Id": "C7",
          "ConnectionType": "Storage",
          "Links": { "TargetEndpointGroups": [link(target)] },
        },
      ),
    ]),
  )
  let reads = []
  let client = {
    ..saved,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (saved.resource_get)(c, path, headers, budget)
    },
  }
  let volume = client.get(uri).volume()
  assert_eq(volume.connection_uris().value(), Some([first, missing, last]))
  assert_eq(reads, [uri])
  let result = volume.connections(client)
  guard result.items is Value([a, b]) else {
    fail("expected two readable records")
  }
  assert_eq([a.uri, b.uri], [first, last])
  assert_eq([a.id, b.id], [Some("C2"), Some("C7")])
  assert_eq(a.name, Some("Archive path"))
  assert_true(b.connection_type is Value("Storage"))
  assert_eq(b.target_endpoint_group_uris.value(), Some([target]))
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [uri, first, missing, last])
}

///|
async test "missing null and empty connection declarations issue no saved reads" {
  let uri = "/redfish/v1/Storage/array/Disks/09"
  let absent = parse_resource(uri, {
    "Connections@odata.count": 1,
    "Links": { "Connections": [{ "@odata.id": "/redfish/v1/Connections/C7" }] },
  }).volume()
  let unset = parse_resource(uri, { "Connections": null }).volume()
  let empty = parse_resource(uri, { "Connections": [] }).volume()
  assert_true(absent.connection_uris() is Missing)
  assert_true(unset.connection_uris() is Null)
  assert_true(empty.connection_uris() is Value([]))
  let saved = Client::from_inventory(Map([]))
  let reads = []
  let client = {
    ..saved,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (saved.resource_get)(c, path, headers, budget)
    },
  }
  for volume in [absent, unset, empty] {
    let result = volume.connections(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(reads.is_empty())
}
