///|
async test "each storage resource keeps its own reported nullable threshold entries and order" {
  let fs = "/redfish/v1/StorageServices/site/FileSystems/0"
  let pool = "/redfish/v1/StorageServices/site/Pools/0"
  let volume = "/redfish/v1/StorageServices/site/Volumes/0"
  let archive = Client::from_inventory(
    Map([
      (fs, { "LowSpaceWarningThresholdPercents": [15, null, 5, 15] }),
      (pool, { "LowSpaceWarningThresholdPercents": [20, 10] }),
      (
        volume,
        {
          "LowSpaceWarningThresholdPercents": [10, 5, 0],
          "RemainingCapacityPercent": 0,
          "Links": { "ProvidingStoragePool": { "@odata.id": Json::string(pool) } },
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
  let a = client.get_file_system(fs)
  let b = client.get_storage_pool(pool)
  let c = client.get(volume).volume()
  assert_true(a.low_space_warning_threshold_percents() is Value([Value(15L), Null, Value(5L), Value(15L)]))
  assert_true(b.low_space_warning_threshold_percents() is Value([Value(20L), Value(10L)]))
  assert_true(c.low_space_warning_threshold_percents() is Value([Value(10L), Value(5L), Value(0L)]))
  assert_eq(seen, [fs, pool, volume])
}

///|
test "absent null and empty low-space thresholds never substitute remaining capacity" {
  let fs = "/redfish/v1/StorageServices/site/FileSystems/0"
  let pool = "/redfish/v1/StorageServices/site/Pools/0"
  let volume = "/redfish/v1/StorageServices/site/Volumes/0"
  let missing = parse_resource(fs, { "RemainingCapacityPercent": 4 }).file_system()
  let unset = parse_resource(pool, {
    "LowSpaceWarningThresholdPercents": null,
    "RemainingCapacityPercent": 4,
  }).storage_pool()
  let empty = parse_resource(volume, {
    "LowSpaceWarningThresholdPercents": [],
    "RemainingCapacityPercent": 4,
  }).volume()
  assert_true(missing.low_space_warning_threshold_percents() is Missing)
  assert_true(unset.low_space_warning_threshold_percents() is Null)
  assert_true(empty.low_space_warning_threshold_percents() is Value([]))
}
