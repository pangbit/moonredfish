///|
async test "manager reported firmware string, active image and applicable images stay separate" {
  let manager = "/redfish/v1/Managers/demo"
  let active = "/redfish/v1/UpdateService/FirmwareInventory/manager-current"
  let first = "/redfish/v1/UpdateService/FirmwareInventory/manager-available-A"
  let missing = "/redfish/v1/UpdateService/FirmwareInventory/unavailable"
  let second = "/redfish/v1/UpdateService/FirmwareInventory/manager-available-B"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        manager,
        {
          "FirmwareVersion": "vendor-man-01",
          "ManagerDiagnosticData": link(manager + "/unrequested-diag"),
          "Links": {
            "ActiveSoftwareImage": link(active),
            "SoftwareImages": [link(first), link(missing), link(second)],
          },
        },
      ),
      (
        active,
        {
          "Id": "manager-current",
          "Version": "07.009",
          "Updateable": false,
          "RelatedItem": [link(manager)],
        },
      ),
      (
        first,
        {
          "Id": "manager-available-A",
          "Version": "08.0",
          "Updateable": true,
          "ImageURI": "https://example.invalid/no-binary",
        },
      ),
      (second, { "Id": "manager-available-B", "Version": null }),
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
  let owner = client.get(manager).manager_info()
  assert_eq(owner.firmware_version.value(), Some("vendor-man-01"))
  assert_eq(owner.active_software_image_uri().value(), Some(active))
  assert_eq(owner.software_image_uris().value(), Some([first, missing, second]))
  assert_eq(seen, [manager])
  guard owner.active_software_image(client) is Value(current) else {
    fail("expected explicitly active firmware metadata")
  }
  assert_eq(current.resource.uri, active)
  assert_eq(current.version.value(), Some("07.009"))
  assert_eq(current.updateable.value(), Some(false))
  assert_eq(seen, [manager, active])
  let result = owner.software_images(client)
  guard result.items is Value([a, b]) else {
    fail("expected only available applicable firmware summaries")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.version.value(), Some("08.0"))
  assert_eq(a.updateable.value(), Some(true))
  assert_true(b.version is Null)
  assert_true(b.updateable is Missing)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(seen, [manager, active, first, missing, second])
}

///|
async test "a reported manager version and applicable metadata never imply an active image" {
  let manager = "/redfish/v1/Managers/demo"
  let candidate = {
    "@odata.id": "/redfish/v1/UpdateService/FirmwareInventory/preferred",
  }
  let missing = parse_resource(manager, {
    "FirmwareVersion": "08.0",
    "Links": { "SoftwareImages": [candidate] },
  }).manager_info()
  let unset = parse_resource(manager, {
    "SoftwareImages": [candidate],
    "Links": { "ActiveSoftwareImage": null },
  }).manager_info()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(missing.active_software_image_uri() is Missing)
  assert_true(missing.active_software_image(client) is Missing)
  assert_true(unset.active_software_image_uri() is Null)
  assert_true(unset.active_software_image(client) is Null)
  assert_true(unset.software_image_uris() is Missing)
  assert_true(unset.software_images(client).items is Null)
  assert_eq(seen, [])
}
