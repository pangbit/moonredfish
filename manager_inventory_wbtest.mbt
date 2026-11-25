///|
async test "typed managers use the declared paged catalog and retain partial members" {
  let root_uri = "/redfish/v1/"
  let catalog = "/redfish/v1/Managers/catalog"
  let cursor = catalog + "?cursor=next"
  let first = catalog + "/B"
  let missing = catalog + "/unavailable"
  let second = catalog + "/A"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        root_uri,
        {
          "Managers": link(catalog),
          "Links": {
            "ManagerProvidingService": link(
              "/redfish/v1/Managers/unrequested-provider",
            ),
          },
        },
      ),
      (
        catalog,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(cursor),
        },
      ),
      (cursor, { "Members": [link(second)] }),
      (
        first,
        {
          "Id": "B",
          "ManagerType": "BMC",
          "FirmwareVersion": "01.12",
          "Status": { "Health": "OK", "HealthRollup": "Warning" },
          "ManagerDiagnosticData": link(first + "/unrequested-diagnostics"),
        },
      ),
      (
        second,
        {
          "Id": "A",
          "ManagerType": "VendorManager",
          "FirmwareVersion": null,
          "Links": { "ManagedBy": [link(first)] },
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
  let items = client.list_managers(root)
  guard items.items is Value([a, b]) else {
    fail("expected readable managers from both declared pages")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.manager_type.value(), Some("BMC"))
  assert_eq(a.firmware_version.value(), Some("01.12"))
  assert_eq(a.status.value().unwrap().health_rollup.value(), Some("Warning"))
  assert_eq(b.manager_type.value(), Some("VendorManager"))
  assert_true(b.firmware_version is Null)
  assert_true(b.status is Missing)
  assert_eq(items.failures.length(), 1)
  assert_true(items.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [root_uri, catalog, cursor, first, missing, second])
}

///|
async test "typed managers never use a nested catalog or provider as a fallback" {
  let root_uri = "/redfish/v1/"
  let no_catalog = parse_resource(root_uri, {
    "Links": {
      "Managers": { "@odata.id": "/redfish/v1/Managers/catalog" },
      "ManagerProvidingService": {
        "@odata.id": "/redfish/v1/Managers/provider",
      },
    },
  })
  let unset = parse_resource(root_uri, {
    "Managers": null,
    "Links": {
      "ManagerProvidingService": {
        "@odata.id": "/redfish/v1/Managers/provider",
      },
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
  assert_true(client.list_managers(no_catalog).items is Null)
  assert_true(client.list_managers(unset).items is Null)
  assert_eq(seen, [])
}
