///|
async test "storage pools preserve exact category capacities and never follow allocation links" {
  let owner = "/redfish/v1/StorageServices/catalog/B"
  let pools = owner + "/Pools"
  let next = pools + "?$skiptoken=second"
  let first = pools + "/B"
  let unavailable = pools + "/unavailable"
  let last = pools + "/A"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let wire = @json.parse(
    (
      #|{"Id":"B","Status":{"Health":"Warning"},"Capacity":{
      #| "Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":9007199254740992,"GuaranteedBytes":0,"ProvisionedBytes":null},
      #| "Metadata":null,"Snapshot":{"AllocatedBytes":0},"IsThinProvisioned":false},
      #| "AllocatedVolumes":{"@odata.id":"/redfish/v1/StorageServices/ignored/volumes"},
      #| "CapacitySources":[{"ProvidingDrives":{"@odata.id":"/redfish/v1/StorageServices/ignored/media"}}],
      #| "Metrics":{"@odata.id":"/redfish/v1/StorageServices/ignored/metrics"}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        { "StoragePools": link(pools), "Volumes": link(owner + "/Exports") },
      ),
      (
        pools,
        {
          "Members": [link(first), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (first, wire),
      (last, { "Id": "A", "Capacity": null }),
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
  let service = client.get_storage_service(owner)
  assert_eq(reads, [owner])
  let inventory = service.storage_pools(client)
  guard inventory.items is Value([b, a]) &&
    b.capacity is Value(capacity) &&
    capacity.data is Value(data) &&
    capacity.snapshot is Value(saved) &&
    b.status is Value(health) else {
    fail("expected the complete local capacity declarations")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(data.allocated_bytes.value(), Some(9007199254740993L))
  assert_eq(data.consumed_bytes.value(), Some(9007199254740992L))
  assert_eq(data.guaranteed_bytes.value(), Some(0L))
  assert_true(data.provisioned_bytes is Null)
  assert_true(capacity.metadata is Null && saved.consumed_bytes is Missing)
  assert_eq(saved.allocated_bytes.value(), Some(0L))
  assert_eq(capacity.is_thin_provisioned.value(), Some(false))
  assert_true(a.capacity is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, pools, next, first, unavailable, last])
  assert_eq(client.get_storage_pool(last).resource.uri, last)
}

///|
async test "a storage service never guesses a collection for absent or null pools" {
  let service = "/redfish/v1/StorageServices/catalog/A"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  for json in [({} : Json), { "StoragePools": null }] {
    let inventory = parse_resource(service, json)
      .storage_service()
      .storage_pools(client)
    assert_true(inventory.items is Null && inventory.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "storage capacity accessors leave missing fields unreported and reject fractional bytes" {
  let path = "/redfish/v1/StorageServices/catalog/B/Pools/A"
  assert_true(parse_resource(path, {}).storage_pool().capacity is Missing)
  let item = parse_resource(path, {
    "Capacity": { "Metadata": { "ConsumedBytes": 17 }, "Snapshot": {} },
  }).storage_pool()
  guard item.capacity is Value(capacity) && capacity.metadata is Value(metadata) else {
    fail("expected independently reported metadata capacity")
  }
  assert_eq(metadata.consumed_bytes.value(), Some(17L))
  assert_true(
    capacity.data is Missing && capacity.is_thin_provisioned is Missing,
  )
  try
    parse_resource(path, { "Capacity": { "Data": { "AllocatedBytes": 0.5 } } }).storage_pool()
  catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected noninteger bytes to fail")
  }
}
