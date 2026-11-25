///|
async test "storage pool keeps its reported zero without following metrics or allocation links" {
  let uri = "/redfish/v1/StorageServices/site/Pools/0"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Capacity": {
            "Data": { "AllocatedBytes": 1024, "ConsumedBytes": 1024 },
          },
          "RemainingCapacityPercent": 0,
          "Metrics": { "@odata.id": uri + "/unrequested-metrics" },
          "AllocatedVolumes": { "@odata.id": uri + "/unrequested-volumes" },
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
  let pool = client.get_storage_pool(uri)
  assert_eq(pool.remaining_capacity_percent().value(), Some(0L))
  assert_eq(seen, [uri])
}

///|
test "storage pool never substitutes a derived percentage from available capacity counters" {
  let uri = "/redfish/v1/StorageServices/site/Pools/0"
  let capacity : Json = {
    "Data": { "AllocatedBytes": 8, "ConsumedBytes": 2 },
  }
  let missing = parse_resource(uri, { "Capacity": capacity }).storage_pool()
  let explicit = parse_resource(uri, {
    "Capacity": capacity,
    "RemainingCapacityPercent": null,
  }).storage_pool()
  let reported = parse_resource(uri, {
    "Capacity": capacity,
    "RemainingCapacityPercent": 70,
  }).storage_pool()
  assert_true(missing.remaining_capacity_percent() is Missing)
  assert_true(explicit.remaining_capacity_percent() is Null)
  assert_eq(reported.remaining_capacity_percent().value(), Some(70L))
  assert_eq(
    explicit.capacity.value().unwrap().data.value().unwrap().allocated_bytes.value(),
    Some(8L),
  )
}
