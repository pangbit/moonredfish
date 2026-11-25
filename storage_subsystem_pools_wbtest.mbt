///|
async test "compute storage pools come from their own subsystem's declaration" {
  let system = "/redfish/v1/Systems/node"
  let storage = system + "/Storage"
  let array = storage + "/array"
  let pools = array + "/Pools"
  let next = pools + "?cursor=second"
  let first = pools + "/B"
  let unavailable = pools + "/unavailable"
  let last = pools + "/A"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (system, { "Storage": link(storage) }),
      (storage, { "Members": [link(array)] }),
      (
        array,
        {
          "Id": "array",
          "StoragePools": link(pools),
          "Volumes": link(array + "/Volumes"),
          "Drives": [link("/redfish/v1/Chassis/rack/Drives/0")],
        },
      ),
      (
        pools,
        {
          "Members": [link(first), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "B",
          "Status": { "Health": "OK" },
          "Capacity": { "Data": { "AllocatedBytes": 1073741824 } },
          "AllocatedVolumes": link(first + "/Allocated"),
        },
      ),
      (last, { "Id": "A", "Capacity": null }),
    ]),
  )
  let reads : Array[String] = []
  let storage_client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let owner = storage_client.get(system).system_info()
  guard owner.storage(storage_client).items is Value([subsystem]) else {
    fail("expected declared storage on the compute system")
  }
  assert_eq(subsystem.storage_pools_uri().value(), Some(pools))
  assert_eq(reads, [system, storage, array])
  let inventory = subsystem.storage_pools(storage_client)
  guard inventory.items is Value([a, b]) &&
    a.capacity is Value(capacity) &&
    capacity.data is Value(data) else {
    fail("expected local reported pools over two pages")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(data.allocated_bytes.value(), Some(1073741824L))
  assert_eq(a.status.value().unwrap().health.value(), Some("OK"))
  assert_true(b.capacity is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [
    system, storage, array, pools, next, first, unavailable, last,
  ])
}

///|
async test "subsystem does not infer storage pools from service, volume or drive links" {
  let array = "/redfish/v1/Systems/node/Storage/array"
  let unread = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..unread,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (unread.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(array, {
    "Volumes": { "@odata.id": "/redfish/v1/Systems/node/Storage/array/Volumes" },
    "Links": {
      "StoragePools": [
        { "@odata.id": "/redfish/v1/StorageServices/demo/Pools/B" },
      ],
    },
  }).storage()
  let unreported = parse_resource(array, { "StoragePools": null }).storage()
  assert_true(absent.storage_pools_uri() is Missing)
  assert_true(unreported.storage_pools_uri() is Null)
  for owner in [absent, unreported] {
    let result = owner.storage_pools(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}
