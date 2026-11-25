///|
async test "file-system remaining capacity observations are precise and separate" {
  let first = "/redfish/v1/StorageServices/catalog/B/FileSystems/0"
  let second = "/redfish/v1/StorageServices/catalog/B/FileSystems/1"
  let high = @json.parse(
    (
      #|{"Capacity":{"Data":{"AllocatedBytes":18014398509481986,"ConsumedBytes":9007199254740993}},
      #|"RemainingCapacity":{"Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":null}},
      #|"RemainingCapacityPercent":50,"Metrics":{"@odata.id":"/redfish/v1/unused-metrics"}}
    ),
    preserve_number_repr=true,
  )
  let archive = Client::from_inventory(
    Map([
      (first, high),
      (
        second,
        {
          "Capacity": {
            "Data": { "AllocatedBytes": 1024, "ConsumedBytes": 1024 },
          },
          "RemainingCapacity": { "Data": { "AllocatedBytes": 0 } },
          "RemainingCapacityPercent": 0,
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
  let a = client.get_file_system(first)
  let total = a.data_capacity().value().unwrap()
  let remaining = a.remaining_data_capacity().value().unwrap()
  assert_eq(total.allocated_bytes.value(), Some(18014398509481986L))
  assert_eq(total.consumed_bytes.value(), Some(9007199254740993L))
  assert_eq(remaining.allocated_bytes.value(), Some(9007199254740993L))
  assert_true(remaining.consumed_bytes is Null)
  assert_eq(a.remaining_capacity_percent().value(), Some(50L))
  let b = client.get_file_system(second)
  assert_eq(b.remaining_capacity_percent().value(), Some(0L))
  assert_eq(
    b.remaining_data_capacity().value().unwrap().allocated_bytes.value(),
    Some(0L),
  )
  assert_eq(seen, [first, second])
}

///|
test "file-system missing or null remaining capacity is not computed" {
  let uri = "/redfish/v1/StorageServices/catalog/B/FileSystems/0"
  let missing = parse_resource(uri, {
    "Capacity": { "Data": { "AllocatedBytes": 8, "ConsumedBytes": 1 } },
    "Metrics": { "@odata.id": "/redfish/v1/unused" },
  }).file_system()
  let explicit = parse_resource(uri, {
    "Capacity": { "Data": { "AllocatedBytes": 8, "ConsumedBytes": 1 } },
    "RemainingCapacity": { "Data": null },
    "RemainingCapacityPercent": null,
  }).file_system()
  assert_true(missing.remaining_data_capacity() is Missing)
  assert_true(missing.remaining_capacity_percent() is Missing)
  assert_true(explicit.remaining_data_capacity() is Null)
  assert_true(explicit.remaining_capacity_percent() is Null)
  assert_eq(
    explicit.data_capacity().value().unwrap().allocated_bytes.value(),
    Some(8L),
  )
}
