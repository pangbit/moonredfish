///|
async test "volume inline source bytes are exact and separate from volume capacity and providers" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/0"
  let wire = @json.parse(
    (
      #|{"CapacityBytes":2048,"CapacitySources@odata.count":2,"CapacitySources":[
      #| {"ProvidedCapacity":{"Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":0}},
      #|  "ProvidingPools":{"@odata.id":"/redfish/v1/StorageServices/site/ignored-provider-pools"}}]}
    ),
    preserve_number_repr=true,
  )
  let archive = Client::from_inventory(Map([(uri, wire)]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let volume = client.get(uri).volume()
  guard volume.capacity_sources() is Value([row]) &&
    row.provided_capacity is Value(capacity) &&
    capacity.data is Value(data) else {
    fail("expected one supplied source row")
  }
  assert_eq(volume.capacity_bytes.value(), Some(2048.0))
  assert_eq(volume.capacity_sources_count().value(), Some(2L))
  assert_eq(data.allocated_bytes.value(), Some(9007199254740993L))
  assert_eq(data.consumed_bytes.value(), Some(0L))
  assert_true(capacity.snapshot is Missing)
  assert_eq(seen, [uri])
}

///|
test "a volume keeps independent reported count and array presence" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/0"
  let missing = parse_resource(uri, {}).volume()
  let unset = parse_resource(uri, {
    "CapacitySources": null,
    "CapacitySources@odata.count": null,
  }).volume()
  let empty = parse_resource(uri, {
    "CapacitySources": [],
    "CapacitySources@odata.count": 0,
  }).volume()
  let rows = parse_resource(uri, {
    "CapacitySources": [{ "ProvidedCapacity": {} }],
  }).volume()
  assert_true(missing.capacity_sources() is Missing)
  assert_true(missing.capacity_sources_count() is Missing)
  assert_true(unset.capacity_sources() is Null)
  assert_true(unset.capacity_sources_count() is Null)
  assert_true(empty.capacity_sources() is Value([]))
  assert_eq(empty.capacity_sources_count().value(), Some(0L))
  assert_true(rows.capacity_sources() is Value([{ provided_capacity: Value(_) }]))
  assert_true(rows.capacity_sources_count() is Missing)
}
