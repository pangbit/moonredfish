///|
async test "storage group mappings keep group order, LUN scope and partial failures" {
  let owner = "/redfish/v1/Storage/array"
  let catalog = owner + "/AccessSets"
  let next = catalog + "?page=2"
  let b = catalog + "/B"
  let missing = catalog + "/unavailable"
  let a = catalog + "/A"
  let volume = owner + "/Disks/41"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let saved = Client::from_inventory(
    Map([
      (
        owner,
        {
          "StorageGroups": link(catalog),
          "StoragePools": link(owner + "/Pools"),
          "Volumes": link(owner + "/Disks"),
        },
      ),
      (
        catalog,
        {
          "Members": [link(b), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(a)] }),
      (
        b,
        {
          "Id": "B",
          "Status": { "State": "Enabled", "Health": "OK", "HealthRollup": "Warning" },
          "MappedVolumes": [
            { "LogicalUnitNumber": "0007", "Volume": link(volume) },
          ],
        },
      ),
      (
        a,
        {
          "Id": "A",
          "MappedVolumes": [{ "LogicalUnitNumber": 0, "Volume": link(volume) }],
        },
      ),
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
  let result = client.get(owner).storage().storage_groups(client)
  guard result.items is Value([batch, archive]) else {
    fail("expected both readable groups")
  }
  assert_eq([batch.resource.id, archive.resource.id], [Some("B"), Some("A")])
  guard batch.status is Value(status) else { fail("expected storage group B status") }
  assert_true(status.state is Value("Enabled") && status.health is Value("OK"))
  assert_true(status.health_rollup is Value("Warning") && archive.status is Missing)
  guard batch.mapped_volumes is Value([Value(first)]) &&
    archive.mapped_volumes is Value([Value(second)]) else {
    fail("expected a mapping in each group")
  }
  assert_true(
    first.logical_unit_number is Value("0007") &&
    second.logical_unit_number is Value("0"),
  )
  assert_true(first.volume_uri is Value(uri) && uri == volume)
  assert_eq(first.volume_uri.value(), second.volume_uri.value())
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, catalog, next, b, missing, a])
  reads.clear()
  let alternatives : Json = {
    "StoragePools": link(owner + "/Pools"),
    "Volumes": link(owner + "/Disks"),
    "Connections": link(owner + "/Connections"),
  }
  for
    body in (
      [
        alternatives,
        { "StorageGroups": null },
        { "StorageGroups": {} },
        { "StorageGroups": { "@odata.id": "" } },
      ] : Array[Json]) {
    let result = parse_resource(owner, body).storage().storage_groups(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(reads.is_empty())
}

///|
test "stored group mapping fields distinguish missing, null, empty and exact LUN text" {
  let read = (json : Json) => {
    parse_resource("/redfish/v1/StorageGroups/B", json).storage_group().mapped_volumes
  }
  assert_true(
    read({ "Volumes": [{ "@odata.id": "/redfish/v1/Volumes/legacy" }] })
    is Missing,
  )
  assert_true(read({ "MappedVolumes": null }) is Null)
  assert_true(read({ "MappedVolumes": [] }) is Value([]))
  let wire = @json.parse(
    (
      #|{"MappedVolumes":[null,{},{"LogicalUnitNumber":null,"Volume":null},{"LogicalUnitNumber":9007199254740993}]}
    ),
    preserve_number_repr=true,
  )
  guard read(wire) is Value([Null, Value(absent), Value(unset), Value(large)]) else {
    fail("expected the four reported mapping positions")
  }
  assert_true(
    absent.logical_unit_number is Missing && absent.volume_uri is Missing,
  )
  assert_true(unset.logical_unit_number is Null && unset.volume_uri is Null)
  assert_true(
    large.logical_unit_number is Value("9007199254740993") &&
    large.volume_uri is Missing,
  )
}

///|
test "storage group status preserves its own declaration and individual fields" {
  let uri = "/redfish/v1/Storage/array/AccessSets/9"
  let linked = parse_resource(uri, {
    "Links": {
      "ParentStorageGroups": [
        { "@odata.id": "/redfish/v1/Storage/array/AccessSets/B" },
      ],
    },
    "Volumes": [{ "@odata.id": "/redfish/v1/Storage/array/Disks/73" }],
  }).storage_group()
  assert_true(linked.status is Missing)
  assert_true(
    parse_resource(uri, { "Status": null }).storage_group().status is Null,
  )
  let partial = parse_resource(uri, {
    "Status": { "Health": null, "State": "VendorState" },
  }).storage_group()
  guard partial.status is Value(status) else {
    fail("expected the group's partial status")
  }
  assert_true(
    status.health is Null &&
    status.health_rollup is Missing &&
    status.state is Value("VendorState"),
  )
}
