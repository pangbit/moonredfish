///|
async test "inline file-system source rows retain exact values and never fetch their providers" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/0"
  let wire = @json.parse(
    (
      #|{"CapacitySources@odata.count":3,"CapacitySources":[
      #| {"ProvidedCapacity":{"Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":0},"Metadata":null},
      #|  "ProvidingPools":{"@odata.id":"/redfish/v1/StorageServices/site/unrequested-pools"}},
      #| {"ProvidedCapacity":{"Snapshot":{"AllocatedBytes":8192}},
      #|  "ProvidingVolumes":{"@odata.id":"/redfish/v1/StorageServices/site/unrequested-volumes"}}]}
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
  let fs = client.get_file_system(uri)
  guard fs.capacity_sources() is Value([first, second]) &&
    first.provided_capacity is Value(a) &&
    a.data is Value(data) &&
    second.provided_capacity is Value(b) &&
    b.snapshot is Value(saved) else {
    fail("expected two separately reported capacity categories")
  }
  assert_eq(fs.capacity_sources_count().value(), Some(3L))
  assert_eq(data.allocated_bytes.value(), Some(9007199254740993L))
  assert_eq(data.consumed_bytes.value(), Some(0L))
  assert_true(a.metadata is Null && a.snapshot is Missing && b.data is Missing)
  assert_eq(saved.allocated_bytes.value(), Some(8192L))
  assert_true(saved.consumed_bytes is Missing)
  assert_eq(seen, [uri])
}

///|
test "inline source items do not supply a count or turn null into an empty list" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/0"
  let missing = parse_resource(uri, {}).file_system()
  let unset = parse_resource(uri, {
    "CapacitySources": null,
    "CapacitySources@odata.count": null,
  }).file_system()
  let empty = parse_resource(uri, {
    "CapacitySources": [],
    "CapacitySources@odata.count": 0,
  }).file_system()
  let rows = parse_resource(uri, {
    "CapacitySources": [{}, { "ProvidedCapacity": null }],
  }).file_system()
  assert_true(missing.capacity_sources() is Missing)
  assert_true(missing.capacity_sources_count() is Missing)
  assert_true(unset.capacity_sources() is Null)
  assert_true(unset.capacity_sources_count() is Null)
  assert_true(empty.capacity_sources() is Value([]))
  assert_eq(empty.capacity_sources_count().value(), Some(0L))
  guard rows.capacity_sources() is Value([a, b]) else {
    fail("expected two distinct reported rows")
  }
  assert_true(a.provided_capacity is Missing && b.provided_capacity is Null)
  assert_true(rows.capacity_sources_count() is Missing)
}
