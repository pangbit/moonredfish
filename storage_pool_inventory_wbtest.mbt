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

///|
test "saved pool type and supported lists retain their separate declarations" {
  let path = "/redfish/v1/StorageServices/demo/StoragePools/A"
  let pool = parse_resource(path, {
    "PoolType": ["Block", null, "FuturePool"],
    "SupportedPoolTypes": ["File", "Block", "File"],
    "SupportedProvisioningPolicies": ["Thin", "", null, "FuturePolicy"],
    "SupportedRAIDTypes": ["RAID6", "FutureRAID", "RAID1", "RAID6"],
  }).storage_pool()
  assert_true(pool.pool_type() is Value([Value("Block"), Null, Value("FuturePool")]))
  assert_true(pool.supported_pool_types() is Value([Value("File"), Value("Block"), Value("File")]))
  assert_true(pool.supported_provisioning_policies() is Value([Value("Thin"), Value(""), Null, Value("FuturePolicy")]))
  assert_true(pool.supported_raid_types() is Value([Value("RAID6"), Value("FutureRAID"), Value("RAID1"), Value("RAID6")]))
  let legacy = parse_resource(path, { "PoolType": ["Object"] }).storage_pool()
  assert_true(legacy.supported_pool_types() is Missing)
  let supported = parse_resource(path, {
    "SupportedPoolTypes": ["File"], "Capacity": { "IsThinProvisioned": true },
  }).storage_pool()
  assert_true(supported.pool_type() is Missing && supported.supported_provisioning_policies() is Missing)
  assert_true(supported.supported_raid_types() is Missing)
}

///|
test "saved pool lists distinguish missing, explicit null and empty arrays" {
  let path = "/redfish/v1/StorageServices/demo/StoragePools/B"
  let absent = parse_resource(path, {}).storage_pool()
  let unset = parse_resource(path, {
    "PoolType": null, "SupportedPoolTypes": null, "SupportedProvisioningPolicies": null, "SupportedRAIDTypes": null,
  }).storage_pool()
  let empty = parse_resource(path, {
    "PoolType": [], "SupportedPoolTypes": [], "SupportedProvisioningPolicies": [], "SupportedRAIDTypes": [],
  }).storage_pool()
  for f in [absent.pool_type(), absent.supported_pool_types(), absent.supported_provisioning_policies(), absent.supported_raid_types()] {
    assert_true(f is Missing)
  }
  for f in [unset.pool_type(), unset.supported_pool_types(), unset.supported_provisioning_policies(), unset.supported_raid_types()] {
    assert_true(f is Null)
  }
  for f in [empty.pool_type(), empty.supported_pool_types(), empty.supported_provisioning_policies(), empty.supported_raid_types()] {
    assert_true(f is Value([]))
  }
}

///|
test "pool block sizes preserve each unsigned declaration independently" {
  let path = "/redfish/v1/StorageServices/demo/StoragePools/A"
  let wire = @json.parse(
    "{\"MaxBlockSizeBytes\":18446744073709551615,\"BlockSizeBytes\":512}",
    preserve_number_repr=true,
  )
  let both = parse_resource(path, wire).storage_pool()
  assert_eq(both.max_block_size_bytes().value(), Some(18446744073709551615UL))
  assert_eq(both.block_size_bytes().value(), Some(512UL))
  assert_true(both.capacity is Missing)
  let legacy = parse_resource(path, { "BlockSizeBytes": 0 }).storage_pool()
  assert_true(legacy.max_block_size_bytes() is Missing)
  assert_eq(legacy.block_size_bytes().value(), Some(0UL))
  let modern = parse_resource(path, { "MaxBlockSizeBytes": 0 }).storage_pool()
  assert_eq(modern.max_block_size_bytes().value(), Some(0UL))
  assert_true(modern.block_size_bytes() is Missing)
  let unset = parse_resource(path, {
    "BlockSizeBytes": null, "MaxBlockSizeBytes": null,
  }).storage_pool()
  assert_true(unset.block_size_bytes() is Null && unset.max_block_size_bytes() is Null)
}

///|
test "a pool reads its singular durable identifier and each field's presence" {
  let path = "/redfish/v1/StorageServices/demo/StoragePools/A"
  let pool = fn(body : Json) -> StoragePool raise RedfishError { parse_resource(path, body).storage_pool() }
  let other = pool({ "Id": "A", "Identifiers": [{ "DurableName": "other" }] })
  assert_true(other.identifier() is Missing)
  assert_true(pool({ "Identifier": null }).identifier() is Null)
  guard pool({ "Identifier": {} }).identifier() is Value(empty) else {
    fail("expected an empty identifier object")
  }
  assert_true(empty.durable_name is Missing && empty.durable_name_format is Missing)
  guard pool({ "Identifier": { "DurableName": "", "DurableNameFormat": null } }).identifier() is Value(partial) else {
    fail("expected the reported empty name and null format")
  }
  assert_true(partial.durable_name is Value("") && partial.durable_name_format is Null)
  guard pool({ "Identifier": { "DurableName": "0007-Ab", "DurableNameFormat": "FutureFormat" } }).identifier() is Value(id) else {
    fail("expected a durable identifier")
  }
  assert_true(id.durable_name is Value("0007-Ab") && id.durable_name_format is Value("FutureFormat"))
}

///|
test "saved pool compression and deduplication use and enablement stay independent" {
  let path = "/redfish/v1/StorageServices/demo/StoragePools/A"
  let flags = fn(body : Json) -> Array[Field[Bool]] raise RedfishError {
    let pool = parse_resource(path, body).storage_pool()
    [pool.compressed(), pool.compression_enabled(), pool.deduplicated(), pool.deduplication_enabled()]
  }
  assert_true(flags({
    "Compressed": false,
    "CompressionEnabled": true,
    "Deduplicated": true,
    "DeduplicationEnabled": false,
  }) is [Value(false), Value(true), Value(true), Value(false)])
  assert_true(flags({
    "Compressed": true,
    "CompressionEnabled": false,
    "Deduplicated": false,
    "DeduplicationEnabled": true,
  }) is [Value(true), Value(false), Value(false), Value(true)])
  assert_true(flags({
    "Compressed": null, "DeduplicationEnabled": null,
  }) is [Null, Missing, Missing, Null])
  assert_true(flags({
    "CompressionEnabled": null, "Deduplicated": null,
  }) is [Missing, Null, Null, Missing])
  assert_true(flags({
    "DefaultCompressionBehavior": true,
    "DefaultDeduplicationBehavior": false,
  }) is [Missing, Missing, Missing, Missing])
}

///|
test "saved pool child defaults are independent of use and enablement" {
  let path = "/redfish/v1/StorageServices/demo/StoragePools/A"
  let pool = parse_resource(path, {
    "Compressed": true,
    "CompressionEnabled": true,
    "DefaultCompressionBehavior": false,
    "Deduplicated": false,
    "DeduplicationEnabled": false,
    "DefaultDeduplicationBehavior": true,
  }).storage_pool()
  assert_true(pool.default_compression_behavior() is Value(false))
  assert_true(pool.default_deduplication_behavior() is Value(true))
  let defaults = parse_resource(path, {
    "DefaultCompressionBehavior": true, "DefaultDeduplicationBehavior": false,
  }).storage_pool()
  assert_true(defaults.default_compression_behavior() is Value(true))
  assert_true(defaults.default_deduplication_behavior() is Value(false))
  assert_true(defaults.compressed() is Missing && defaults.compression_enabled() is Missing)
  assert_true(defaults.deduplicated() is Missing && defaults.deduplication_enabled() is Missing)
  let compression = parse_resource(path, {
    "Compressed": false, "CompressionEnabled": true, "DefaultDeduplicationBehavior": null,
  }).storage_pool()
  assert_true(compression.default_compression_behavior() is Missing)
  assert_true(compression.default_deduplication_behavior() is Null)
  let deduplication = parse_resource(path, {
    "Deduplicated": true, "DeduplicationEnabled": false, "DefaultCompressionBehavior": null,
  }).storage_pool()
  assert_true(deduplication.default_deduplication_behavior() is Missing)
  assert_true(deduplication.default_compression_behavior() is Null)
}
