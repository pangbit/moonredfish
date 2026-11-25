///|
async test "service provider comes only from the root's single declared link" {
  let root_uri = "/redfish/v1/"
  let catalog = "/redfish/v1/Managers"
  let provider = "/redfish/v1/Managers/providers/current"
  let ignored = catalog + "/first"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        root_uri,
        {
          "Managers": link(catalog),
          "Links": {
            "ManagerProvidingService": link(provider),
            "Sessions": link("/redfish/v1/SessionService/Sessions"),
          },
        },
      ),
      (catalog, { "Members": [link(ignored)] }),
      (
        provider,
        {
          "Id": "current",
          "ManagerType": "BMC",
          "FirmwareVersion": "01.12",
          "Status": { "Health": "Warning" },
          "ManagerDiagnosticData": link(provider + "/Diagnostics"),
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
  let root = client.service_root()
  assert_eq(root.manager_providing_service_uri().value(), Some(provider))
  assert_eq(seen, [root_uri])
  guard client.manager_providing_service(root) is Value(item) else {
    fail("expected the exact manager identified by the service")
  }
  assert_eq(item.resource.uri, provider)
  assert_eq(item.manager_type.value(), Some("BMC"))
  assert_eq(item.firmware_version.value(), Some("01.12"))
  assert_eq(item.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(seen, [root_uri, provider])
}

///|
async test "service provider absence is not inferred and a declared read failure stays visible" {
  let root_uri = "/redfish/v1/"
  let missing = "/redfish/v1/Managers/unavailable"
  let absent = parse_resource(root_uri, {
    "ManagerProvidingService": { "@odata.id": "/redfish/v1/Managers/top-only" },
    "Managers": { "@odata.id": "/redfish/v1/Managers" },
  })
  let unset = parse_resource(root_uri, {
    "Links": {
      "ManagerProvidingService": null,
      "Sessions": { "@odata.id": "/redfish/v1/SessionService/Sessions" },
    },
  })
  let bad = parse_resource(root_uri, {
    "Links": {
      "ManagerProvidingService": { "@odata.id": Json::string(missing) },
    },
  })
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(absent.manager_providing_service_uri() is Missing)
  assert_true(unset.manager_providing_service_uri() is Null)
  assert_true(client.manager_providing_service(absent) is Missing)
  assert_true(client.manager_providing_service(unset) is Null)
  assert_eq(seen, [])
  try client.manager_providing_service(bad) catch {
    HttpStatus(404) => ()
    _ => fail("expected an explicit provider HTTP failure")
  } noraise {
    _ => fail("a declared 404 must not become provider absence")
  }
  assert_eq(seen, [missing])
}
