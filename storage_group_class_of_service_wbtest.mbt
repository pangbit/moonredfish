///|
async test "group class reads one declared summary and preserves its version" {
  let path = "/redfish/v1/StorageServices/site/ClassesOfService/batch"
  let group = parse_resource("/redfish/v1/Storage/array/AccessSets/B", {
    "Links": { "ClassOfService": { "@odata.id": Json::string(path) } },
    "Volumes": [{ "@odata.id": "/redfish/v1/Storage/array/Disks/41" }],
  }).storage_group()
  let reads = []
  let body : Json = {
    "Id": "batch",
    "ClassOfServiceVersion": "01.04.002",
    "DataProtectionLinesOfService": [
      { "@odata.id": "/redfish/v1/StorageServices/site/Protection/local" },
    ],
  }
  let client = drive_volume_fixture(
    Map([(path, (200, body.stringify()))]),
    reads,
  )
  assert_eq(group.class_of_service_uri().value(), Some(path))
  assert_true(reads.is_empty())
  guard group.class_of_service(client) is Value(policy) else {
    fail("expected the group's declared class")
  }
  assert_eq(policy.resource.id, Some("batch"))
  assert_eq(policy.resource.uri, path)
  assert_eq(policy.version.value(), Some("01.04.002"))
  assert_eq(reads, [path])
}

///|
async test "undeclared and null group classes make no reads and a declared 404 propagates" {
  let owner = "/redfish/v1/Storage/array/AccessSets/A"
  let path = "/redfish/v1/StorageServices/site/ClassesOfService/unavailable"
  let missing = parse_resource(owner, {
    "MappedVolumes": [
      { "Volume": { "@odata.id": "/redfish/v1/Storage/array/Disks/41" } },
    ],
  }).storage_group()
  let unset = parse_resource(owner, { "Links": { "ClassOfService": null } }).storage_group()
  let declared = parse_resource(owner, {
    "Links": { "ClassOfService": { "@odata.id": Json::string(path) } },
  }).storage_group()
  let reads = []
  let client = drive_volume_fixture(Map([(path, (404, "{}"))]), reads)
  assert_true(
    missing.class_of_service_uri() is Missing &&
    missing.class_of_service(client) is Missing,
  )
  assert_true(
    unset.class_of_service_uri() is Null &&
    unset.class_of_service(client) is Null,
  )
  assert_true(reads.is_empty())
  try declared.class_of_service(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected a 404 from the declared class")
  }
  assert_eq(reads, [path])
}
