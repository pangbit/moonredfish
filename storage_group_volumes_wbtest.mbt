///|
async test "a storage group reads its volume list independently of LUN mappings" {
  let owner = "/redfish/v1/Storage/array/AccessSets/B"
  let base = "/redfish/v1/Storage/array/Disks/"
  let first = base + "09"
  let missing = base + "unavailable"
  let last = base + "73"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let saved = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Volumes": [link(first), link(missing), link(last)],
          "MappedVolumes": [
            { "LogicalUnitNumber": "0007", "Volume": link(base + "41") },
          ],
        },
      ),
      (first, { "Id": "09" }),
      (last, { "Id": "73", "Links": { "StorageGroups": [link(owner)] } }),
    ]),
  )
  let seen = []
  let client = {
    ..saved,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (saved.resource_get)(c, path, headers, budget)
    },
  }
  let group = client.get(owner).storage_group()
  assert_eq(group.volume_uris().value(), Some([first, missing, last]))
  guard group.mapped_volumes is Value([Value(mapping)]) else {
    fail("expected a separate LUN mapping")
  }
  assert_eq(mapping.volume_uri.value(), Some(base + "41"))
  assert_eq(seen, [owner])
  let result = group.volumes(client)
  guard result.items is Value([a, b]) else {
    fail("expected two readable volumes")
  }
  assert_eq([a.resource.id, b.resource.id], [Some("09"), Some("73")])
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [owner, first, missing, last])
}

///|
async test "missing, null or empty group volume declarations never fetch LUN targets" {
  let uri = "/redfish/v1/Storage/array/AccessSets/B"
  let rows : Json = [
    {
      "LogicalUnitNumber": "0",
      "Volume": { "@odata.id": "/redfish/v1/Volumes/41" },
    },
  ]
  let absent = parse_resource(uri, { "MappedVolumes": rows }).storage_group()
  let unset = parse_resource(uri, { "Volumes": null, "MappedVolumes": rows }).storage_group()
  let empty = parse_resource(uri, { "Volumes": [], "MappedVolumes": rows }).storage_group()
  assert_true(absent.volume_uris() is Missing)
  assert_true(unset.volume_uris() is Null)
  assert_true(empty.volume_uris() is Value([]))
  let seen = []
  let client = drive_volume_fixture(Map([]), seen)
  for group in [absent, unset, empty] {
    let result = group.volumes(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(seen.is_empty())
}
