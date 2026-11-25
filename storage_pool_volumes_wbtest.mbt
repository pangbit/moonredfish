///|
async test "allocated volumes read only the selected pool's advertised collection" {
  let owner = "/redfish/v1/StorageServices/catalog/B/Pools/B"
  let collection = owner + "/Allocated"
  let next = collection + "?cursor=second"
  let service = "/redfish/v1/StorageServices/catalog/B"
  let first = service + "/Exports/disk0"
  let unavailable = collection + "/unavailable"
  let last = collection + "/disk1"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "AllocatedVolumes": link(collection),
          "AllocatedPools": link(owner + "/OtherPools"),
          "Links": { "OwningStorageResource": link(service) },
        },
      ),
      (
        collection,
        {
          "Members": [link(first), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "disk0",
          "CapacityBytes": 536870912,
          "RAIDType": "RAID1",
          "Links": { "Drives": [link(service + "/Media/0")] },
        },
      ),
      (
        last,
        {
          "Id": "disk1",
          "CapacityBytes": null,
          "VolumeType": "VendorLayout",
          "Links": { "StoragePools": [link(owner)] },
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let pool = client.get_storage_pool(owner)
  assert_eq(pool.allocated_volumes_uri().value(), Some(collection))
  assert_eq(reads, [owner])
  let volumes = pool.allocated_volumes(client)
  guard volumes.items is Value([a, b]) else {
    fail("expected readable allocated volumes from both pages")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.capacity_bytes.value(), Some(536870912.0))
  assert_eq(a.raid_type.value(), Some("RAID1"))
  assert_true(b.capacity_bytes is Null)
  assert_eq(b.volume_type.value(), Some("VendorLayout"))
  assert_eq(volumes.failures.length(), 1)
  assert_true(volumes.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, collection, next, first, unavailable, last])
}

///|
async test "only a usable AllocatedVolumes declaration can request the collection" {
  let owner = "/redfish/v1/StorageServices/catalog/B/Pools/B"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let unsupported = parse_resource(owner, {
    "Volumes": { "@odata.id": "/redfish/v1/StorageServices/catalog/B/Exports" },
  }).storage_pool()
  let empty = parse_resource(owner, { "AllocatedVolumes": null }).storage_pool()
  let malformed = parse_resource(owner, {
    "AllocatedVolumes": false,
    "Status": { "Health": "OK" },
  }).storage_pool()
  assert_true(unsupported.allocated_volumes_uri() is Missing)
  assert_true(empty.allocated_volumes_uri() is Null)
  for pool in [unsupported, empty] {
    let volumes = pool.allocated_volumes(client)
    assert_true(volumes.items is Null && volumes.failures.is_empty())
  }
  assert_eq(malformed.status.value().unwrap().health.value(), Some("OK"))
  try malformed.allocated_volumes_uri() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a malformed declaration to fail independently")
  }
  assert_eq(reads, [])
}
