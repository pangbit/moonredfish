///|
async test "file-system inventory preserves exact metadata and stays on the declared catalog" {
  let service = "/redfish/v1/StorageServices/catalog/B"
  let catalog = service + "/Files/Inventory"
  let cursor = catalog + "?cursor=next"
  let first = catalog + "/B"
  let missing = catalog + "/unavailable"
  let second = catalog + "/A"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        service,
        {
          "FileSystems": link(catalog),
          "Volumes": link(service + "/unrequested-volumes"),
        },
      ),
      (
        catalog,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(cursor),
        },
      ),
      (cursor, { "Members": [link(second)] }),
      (
        first,
        {
          "Id": "B",
          "Name": "Demo filesystem",
          "BlockSizeBytes": 4096,
          "Capacity": {
            "Data": {
              "AllocatedBytes": Json::number(
                9007199254740993L.to_double(),
                repr="9007199254740993",
              ),
              "ConsumedBytes": 0,
            },
          },
          "RemainingCapacity": { "Data": { "AllocatedBytes": 512 } },
          "ExportedShares": link(first + "/unrequested-shares"),
          "Metrics": link(first + "/unrequested-metrics"),
        },
      ),
      (
        second,
        { "Id": "A", "BlockSizeBytes": null, "Capacity": { "Data": null } },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let owner = client.get_storage_service(service)
  assert_eq(owner.file_systems_uri().value(), Some(catalog))
  assert_eq(seen, [service])
  let inventory = owner.file_systems(client)
  guard inventory.items is Value([a, b]) else {
    fail("expected ordered available file systems from both pages")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.resource.name, Some("Demo filesystem"))
  assert_eq(a.block_size_bytes.value(), Some(4096L))
  let capacity = a.data_capacity().value().unwrap()
  assert_eq(capacity.allocated_bytes.value(), Some(9007199254740993L))
  assert_eq(capacity.consumed_bytes.value(), Some(0L))
  assert_true(b.block_size_bytes is Null)
  assert_true(b.data_capacity() is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [service, catalog, cursor, first, missing, second])
  assert_eq(client.get_file_system(second).resource.uri, second)
  assert_eq(seen, [service, catalog, cursor, first, missing, second, second])
}

///|
async test "a filesystem catalog and capacities are not inferred from other fields" {
  let service = "/redfish/v1/StorageServices/catalog/B"
  let catalog = service + "/supplied-file-systems"
  let uri = catalog + "/0"
  let missing = parse_resource(service, {
    "Links": { "FileSystems": { "@odata.id": Json::string(catalog) } },
  }).storage_service()
  let unset = parse_resource(service, { "FileSystems": null }).storage_service()
  let archive = Client::from_inventory(
    Map([
      (catalog, { "Members": [{ "@odata.id": Json::string(uri) }] }),
      (
        uri,
        {
          "Id": "0",
          "RemainingCapacity": { "Data": { "AllocatedBytes": 512 } },
        },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(missing.file_systems_uri() is Missing)
  assert_true(unset.file_systems_uri() is Null)
  assert_true(missing.file_systems(client).items is Null)
  assert_true(unset.file_systems(client).items is Null)
  assert_eq(seen, [])
  let supplied = client.list_referenced_file_systems(catalog)
  guard supplied.items is Value([item]) else {
    fail("expected one file system from an explicitly supplied catalog")
  }
  assert_eq(item.resource.uri, uri)
  assert_true(item.block_size_bytes is Missing)
  assert_true(item.data_capacity() is Missing)
  assert_eq(seen, [catalog, uri])
}
