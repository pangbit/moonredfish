///|
async test "the volume reports exact capacity categories independently of raw size and remaining percent" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let wire = @json.parse(
    (
      #|{"CapacityBytes":2048,"Capacity":{
      #| "Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":0},
      #| "Metadata":null,"Snapshot":{"AllocatedBytes":0},"IsThinProvisioned":false},
      #| "RemainingCapacityPercent":70,
      #| "Metrics":{"@odata.id":"/redfish/v1/unrequested-metrics"}}
    ),
    preserve_number_repr=true,
  )
  let archive = Client::from_inventory(Map([(uri, wire)]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  let volume = client.get(uri).volume()
  guard volume.capacity_breakdown() is Value(capacity) &&
    capacity.data is Value(data) &&
    capacity.snapshot is Value(saved) else {
    fail("expected a separate volume capacity breakdown")
  }
  assert_eq(volume.capacity_bytes.value(), Some(2048.0))
  assert_eq(data.allocated_bytes.value(), Some(9007199254740993L))
  assert_eq(data.consumed_bytes.value(), Some(0L))
  assert_true(capacity.metadata is Null && saved.consumed_bytes is Missing)
  assert_eq(saved.allocated_bytes.value(), Some(0L))
  assert_eq(capacity.is_thin_provisioned.value(), Some(false))
  assert_eq(volume.remaining_capacity_percent().value(), Some(70L))
  assert_eq(seen, [uri])
}

///|
test "capacity and percent keep their reported absence null and zero without deriving values" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let a = parse_resource(uri, {
    "Capacity": { "Data": { "AllocatedBytes": 1024, "ConsumedBytes": 1024 } },
  }).volume()
  let b = parse_resource(uri, {
    "CapacityBytes": 8192,
    "Capacity": null,
    "RemainingCapacityPercent": null,
  }).volume()
  let c = parse_resource(uri, { "RemainingCapacityPercent": 0 }).volume()
  assert_true(a.remaining_capacity_percent() is Missing)
  assert_true(b.capacity_breakdown() is Null)
  assert_true(b.remaining_capacity_percent() is Null)
  assert_true(c.capacity_breakdown() is Missing)
  assert_eq(c.remaining_capacity_percent().value(), Some(0L))
}
