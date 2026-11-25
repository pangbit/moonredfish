///|
async test "file-system class comes only from its declared link and preserves policy version text" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/B"
  let path = "/redfish/v1/StorageServices/site/Policies/assigned"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "ClassOfService": { "@odata.id": uri + "/unrequested-root-decoy" },
          "Links": { "ClassOfService": { "@odata.id": Json::string(path) } },
        },
      ),
      (
        path,
        {
          "Id": "assigned",
          "ClassOfServiceVersion": "00.07.02",
          "DataProtectionLinesOfService": [{ "@odata.id": path + "/unrequested-protection" }],
          "DataSecurityLinesOfService": [{ "@odata.id": path + "/unrequested-security" }],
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
  let fs = client.get_file_system(uri)
  assert_eq(fs.class_of_service_uri().value(), Some(path))
  assert_eq(seen, [uri])
  guard fs.class_of_service(client) is Value(policy) else {
    fail("expected one class summary from the declared resource")
  }
  assert_eq(policy.resource.uri, path)
  assert_eq(policy.version.value(), Some("00.07.02"))
  assert_eq(seen, [uri, path])
}

///|
async test "a file-system class is not inferred and new null remains observable" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/B"
  let missing = parse_resource(uri, {
    "ClassOfService": { "@odata.id": uri + "/unrequested-root-decoy" },
  }).file_system()
  let unset = parse_resource(uri, {
    "Links": { "ClassOfService": null },
  }).file_system()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  assert_true(missing.class_of_service_uri() is Missing)
  assert_true(missing.class_of_service(client) is Missing)
  assert_true(unset.class_of_service_uri() is Null)
  assert_true(unset.class_of_service(client) is Null)
  assert_eq(seen.length(), 0)
}

///|
async test "failure on an explicitly declared class is not replaced by a different policy" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/B"
  let path = "/redfish/v1/StorageServices/site/Policies/unavailable"
  let fs = parse_resource(uri, {
    "Links": { "ClassOfService": { "@odata.id": Json::string(path) } },
  }).file_system()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  try fs.class_of_service(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the selected resource's missing status")
  }
  assert_eq(seen, [path])
}
