///|
async test "allocated child pools and storage ownership are separate declared reads" {
  let pool = "/redfish/v1/StorageServices/site/Pools/0"
  let storage = "/redfish/v1/Systems/node/Storage/owner"
  let catalog = pool + "/Allocation/direct"
  let page = catalog + "?cursor=next"
  let a = catalog + "/A"
  let missing = catalog + "/unavailable"
  let b = catalog + "/B"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        pool,
        {
          "AllocatedPools": link(catalog),
          "AllocatedVolumes": link(pool + "/unrequested-volumes"),
          "Links": { "OwningStorageResource": link(storage) },
        },
      ),
      (
        catalog,
        {
          "Members": [link(a), link(missing)],
          "Members@odata.nextLink": Json::string(page),
        },
      ),
      (page, { "Members": [link(b)] }),
      (
        a,
        {
          "Id": "A",
          "Capacity": {
            "Data": {
              "AllocatedBytes": Json::number(
                9007199254740993L.to_double(),
                repr="9007199254740993",
              ),
            },
          },
          "AllocatedPools": link(a + "/unrequested-pools"),
        },
      ),
      (b, { "Id": "B", "Status": { "Health": "Warning" } }),
      (
        storage,
        {
          "Id": "owner",
          "Status": { "Health": "OK" },
          "StoragePools": link(storage + "/unrequested-pool-catalog"),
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
  let top = client.get(pool).storage_pool()
  assert_eq(top.owning_storage_resource_uri().value(), Some(storage))
  assert_eq(top.allocated_pools_uri().value(), Some(catalog))
  assert_eq(seen, [pool])
  let children = top.allocated_pools(client)
  guard children.items is Value([first, second]) else {
    fail("expected two readable pools in declaration order")
  }
  assert_eq([first.resource.uri, second.resource.uri], [a, b])
  assert_eq(
    first.capacity.value().unwrap().data.value().unwrap().allocated_bytes.value(),
    Some(9007199254740993L),
  )
  assert_eq(second.status.value().unwrap().health.value(), Some("Warning"))
  assert_true(first.owning_storage_resource_uri() is Missing)
  assert_eq(children.failures.length(), 1)
  assert_true(children.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [pool, catalog, page, a, missing, b])
  guard top.owning_storage_resource(client) is Value(owner) else {
    fail("expected explicitly declared storage, not the path prefix")
  }
  assert_eq(owner.resource.uri, storage)
  assert_eq(owner.status.value().unwrap().health.value(), Some("OK"))
  assert_eq(seen, [pool, catalog, page, a, missing, b, storage])
}

///|
async test "storage pool null or missing declarations do not guess allocations or ownership" {
  let origin = "/redfish/v1/Systems/node/Storage/array/Pools/0"
  let owner = parse_resource(origin, {
    "OwningStorageResource": {
      "@odata.id": "/redfish/v1/Systems/node/Storage/array",
    },
    "AllocatedVolumes": { "@odata.id": origin + "/Volumes" },
    "Links": { "AllocatedPools": { "@odata.id": origin + "/Pools" } },
  }).storage_pool()
  let unset = parse_resource(origin, {
    "AllocatedPools": null,
    "Links": { "OwningStorageResource": null },
  }).storage_pool()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(owner.owning_storage_resource_uri() is Missing)
  assert_true(owner.allocated_pools_uri() is Missing)
  assert_true(unset.owning_storage_resource_uri() is Null)
  assert_true(unset.allocated_pools_uri() is Null)
  assert_true(owner.owning_storage_resource(client) is Missing)
  assert_true(unset.owning_storage_resource(client) is Null)
  assert_true(owner.allocated_pools(client).items is Null)
  assert_true(unset.allocated_pools(client).items is Null)
  assert_eq(seen, [])
}
