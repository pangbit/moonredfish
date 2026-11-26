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
async test "a volume reads only its declared storage groups and keeps a middle failure" {
  let owner = "/redfish/v1/Storage/array/Disks/73"
  let base = "/redfish/v1/Storage/array/AccessSets/"
  let first = base + "A"
  let missing = base + "volume-group-missing"
  let last = base + "B"
  let mapped = "/redfish/v1/Storage/array/Disks/41"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let saved = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Links": { "StorageGroups": [link(first), link(missing), link(last)] },
        },
      ),
      (first, { "Id": "A", "Name": "Archive clients" }),
      (
        last,
        {
          "Id": "B",
          "Volumes": [link(owner)],
          "MappedVolumes": [
            { "LogicalUnitNumber": "0007", "Volume": link(mapped) },
          ],
        },
      ),
      (mapped, { "Id": "41" }),
    ]),
  )
  let reads = []
  let client = {
    ..saved,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (saved.resource_get)(c, uri, headers, budget)
    },
  }
  let volume = client.get(owner).volume()
  assert_eq(volume.storage_group_uris().value(), Some([first, missing, last]))
  assert_eq(reads, [owner])
  let result = volume.storage_groups(client)
  guard result.items is Value([a, b]) else {
    fail("expected both readable groups")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.resource.name, Some("Archive clients"))
  guard b.mapped_volumes is Value([Value(row)]) else {
    fail("expected the saved mapping")
  }
  assert_eq(row.logical_unit_number.value(), Some("0007"))
  assert_eq(row.volume_uri.value(), Some(mapped))
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, first, missing, last])
  reads.clear()
  let other = client.get(mapped).volume().storage_groups(client)
  assert_true(other.items is Null && other.failures.is_empty())
  assert_eq(reads, [mapped])
}

///|
async test "absent null and empty volume storage group declarations have no member reads" {
  let uri = "/redfish/v1/Storage/array/Disks/09"
  let refs : Json = [{ "@odata.id": "/redfish/v1/Storage/array/AccessSets/B" }]
  let absent = parse_resource(uri, {
    "StorageGroups": refs,
    "Links": { "ConsistencyGroups": refs },
  }).volume()
  let unset = parse_resource(uri, { "Links": { "StorageGroups": null } }).volume()
  let empty = parse_resource(uri, { "Links": { "StorageGroups": [] } }).volume()
  assert_true(absent.storage_group_uris() is Missing)
  assert_true(unset.storage_group_uris() is Null)
  assert_true(empty.storage_group_uris() is Value([]))
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  for volume in [absent, unset, empty] {
    let result = volume.storage_groups(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(reads.is_empty())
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
