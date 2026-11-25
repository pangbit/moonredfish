///|
async test "a volume follows only its own declared class summary" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let class_uri = "/redfish/v1/StorageServices/site/Policy/assigned"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "Links": {
            "ClassOfService": { "@odata.id": Json::string(class_uri) },
            "ProvidingStoragePool": { "@odata.id": uri + "/unrequested-pool" },
          },
        },
      ),
      (
        class_uri,
        {
          "ClassOfServiceVersion": "00.08.03",
          "DataSecurityLinesOfService": [{ "@odata.id": class_uri + "/unrequested-security" }],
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
  let volume = client.get(uri).volume()
  assert_eq(volume.class_of_service_uri().value(), Some(class_uri))
  assert_eq(seen, [uri])
  guard volume.class_of_service(client) is Value(policy) else {
    fail("expected the declared class summary")
  }
  assert_eq(policy.resource.uri, class_uri)
  assert_eq(policy.version.value(), Some("00.08.03"))
  assert_eq(seen, [uri, class_uri])
}

///|
async test "a missing volume class is not replaced by top-level metadata or a pool's policy" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let unavailable = "/redfish/v1/StorageServices/site/Policy/unavailable"
  let absent = parse_resource(uri, {
    "ClassOfService": { "@odata.id": "/redfish/v1/unrequested-root-decoy" },
    "Links": { "ProvidingStoragePool": { "@odata.id": uri + "/unrequested-pool" } },
  }).volume()
  let unset = parse_resource(uri, { "Links": { "ClassOfService": null } }).volume()
  let declared = parse_resource(uri, {
    "Links": { "ClassOfService": { "@odata.id": Json::string(unavailable) } },
  }).volume()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  assert_true(absent.class_of_service(client) is Missing)
  assert_true(unset.class_of_service(client) is Null)
  try declared.class_of_service(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the selected volume class's missing status")
  }
  assert_eq(seen, [unavailable])
}
