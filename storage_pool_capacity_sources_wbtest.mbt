///|
async test "storage pool scope and exact reported source values never depend on a local ID match" {
  let a = "/redfish/v1/StorageServices/site/Pools/B"
  let b = "/redfish/v1/Systems/node/Storage/array/Pools/B"
  let wire = @json.parse(
    (
      #|{"Id":"B","CapacitySources@odata.count":2,"CapacitySources":[
      #| {"ProvidedCapacity":{"Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":0}},
      #|  "ProvidingDrives":{"@odata.id":"/redfish/v1/StorageServices/site/unrequested-media"}}]}
    ),
    preserve_number_repr=true,
  )
  let archive = Client::from_inventory(
    Map([
      (a, wire),
      (
        b,
        {
          "Id": "B",
          "CapacitySources@odata.count": 1,
          "CapacitySources": [
            {
              "ProvidedCapacity": { "Metadata": { "GuaranteedBytes": 0 } },
              "ProvidingPools": { "@odata.id": b + "/unrequested-pools" },
            },
          ],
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
  let service = client.get_storage_pool(a)
  let subsystem = client.get_storage_pool(b)
  guard service.capacity_sources() is Value([x]) &&
    subsystem.capacity_sources() is Value([y]) &&
    x.provided_capacity is Value(service_capacity) &&
    y.provided_capacity is Value(subsystem_capacity) &&
    service_capacity.data is Value(data) &&
    subsystem_capacity.metadata is Value(metadata) else {
    fail("each pool should retain its own declared capacity source")
  }
  assert_eq(service.capacity_sources_count().value(), Some(2L))
  assert_eq(subsystem.capacity_sources_count().value(), Some(1L))
  assert_eq(data.allocated_bytes.value(), Some(9007199254740993L))
  assert_eq(data.consumed_bytes.value(), Some(0L))
  assert_eq(metadata.guaranteed_bytes.value(), Some(0L))
  assert_true(service_capacity.metadata is Missing && subsystem_capacity.data is Missing)
  assert_eq(seen, [a, b])
}

///|
test "count, absent array, and present null array are independent within one storage pool" {
  let uri = "/redfish/v1/StorageServices/site/Pools/B"
  let missing = parse_resource(uri, {
    "CapacitySources": [{ "ProvidedCapacity": null }],
  }).storage_pool()
  let explicit = parse_resource(uri, {
    "CapacitySources@odata.count": null,
    "CapacitySources": null,
  }).storage_pool()
  let empty = parse_resource(uri, {
    "CapacitySources@odata.count": 0,
    "CapacitySources": [],
  }).storage_pool()
  assert_true(missing.capacity_sources_count() is Missing)
  assert_true(missing.capacity_sources() is Value([{ provided_capacity: Null }]))
  assert_true(explicit.capacity_sources() is Null)
  assert_true(explicit.capacity_sources_count() is Null)
  assert_true(empty.capacity_sources() is Value([]))
  assert_eq(empty.capacity_sources_count().value(), Some(0L))
}
