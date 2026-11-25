///|
async test "pool replication and replacement count are separate local observations" {
  let uri = "/redfish/v1/StorageServices/site/Pools/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "ReplicationEnabled": true,
          "RecoverableCapacitySourceCount": 0,
          "CapacitySources@odata.count": 1,
          "CapacitySources": [{ "ProvidedCapacity": { "Data": { "AllocatedBytes": 4096 } } }],
          "AllocatedVolumes": { "@odata.id": uri + "/unrequested-volume-catalog" },
          "Links": { "DedicatedSpareDrives": [{ "@odata.id": uri + "/unrequested-spare" }] },
        },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  let pool = client.get_storage_pool(uri)
  assert_eq(pool.replication_enabled().value(), Some(true))
  assert_eq(pool.recoverable_capacity_source_count().value(), Some(0L))
  assert_eq(pool.capacity_sources_count().value(), Some(1L))
  assert_eq(seen, [uri])
}

///|
test "a pool does not substitute active-source count or claimed spares for report states" {
  let uri = "/redfish/v1/StorageServices/site/Pools/B"
  let missing = parse_resource(uri, { "CapacitySources@odata.count": 5 }).storage_pool()
  let unset = parse_resource(uri, {
    "ReplicationEnabled": null,
    "RecoverableCapacitySourceCount": null,
    "CapacitySources@odata.count": 5,
  }).storage_pool()
  let disabled = parse_resource(uri, {
    "ReplicationEnabled": false,
    "RecoverableCapacitySourceCount": 2,
  }).storage_pool()
  assert_true(missing.replication_enabled() is Missing)
  assert_true(missing.recoverable_capacity_source_count() is Missing)
  assert_true(unset.replication_enabled() is Null)
  assert_true(unset.recoverable_capacity_source_count() is Null)
  assert_eq(disabled.replication_enabled().value(), Some(false))
  assert_eq(disabled.recoverable_capacity_source_count().value(), Some(2L))
}
