///|
async test "drive active firmware is independent of its applicable image declarations" {
  let drive_uri = "/redfish/v1/Chassis/rack/Drives/0"
  let active = "/redfish/v1/UpdateService/FirmwareInventory/current"
  let first = "/redfish/v1/UpdateService/FirmwareInventory/available-A"
  let absent = "/redfish/v1/UpdateService/FirmwareInventory/unavailable"
  let second = "/redfish/v1/UpdateService/FirmwareInventory/available-B"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        drive_uri,
        {
          "Links": {
            "ActiveSoftwareImage": link(active),
            "SoftwareImages": [link(first), link(absent), link(second)],
          },
        },
      ),
      (
        active,
        {
          "Id": "current",
          "Version": "01.02",
          "Updateable": false,
          "RelatedItem": [link("/redfish/v1/Chassis/rack/Drives/unrequested")],
        },
      ),
      (
        first,
        {
          "Id": "available-A",
          "Version": "02.01",
          "Updateable": true,
          "ImageURI": "https://example.invalid/not-a-download",
        },
      ),
      (
        second,
        {
          "Id": "available-B",
          "Version": null,
          "Status": { "Health": "Warning" },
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
  let drive = client.get(drive_uri).drive()
  assert_eq(drive.active_software_image_uri().value(), Some(active))
  assert_eq(drive.software_image_uris().value(), Some([first, absent, second]))
  assert_eq(seen, [drive_uri])
  guard drive.active_software_image(client) is Value(current) else {
    fail("expected the explicitly active image summary")
  }
  assert_eq(current.resource.uri, active)
  assert_eq(current.version.value(), Some("01.02"))
  assert_eq(current.updateable.value(), Some(false))
  assert_eq(seen, [drive_uri, active])
  let images = drive.software_images(client)
  guard images.items is Value([a, b]) else {
    fail("expected two readable applicable image summaries")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.version.value(), Some("02.01"))
  assert_true(b.version is Null)
  assert_eq(a.updateable.value(), Some(true))
  assert_true(b.updateable is Missing)
  assert_eq(images.failures.length(), 1)
  assert_true(images.failures.get(absent) is Some(HttpStatus(404)))
  assert_eq(seen, [drive_uri, active, first, absent, second])
}

///|
async test "a null active image does not select the first or a newest applicable image" {
  let uri = "/redfish/v1/Chassis/rack/Drives/0"
  let owner = parse_resource(uri, {
    "SoftwareImages": [
      { "@odata.id": "/redfish/v1/UpdateService/FirmwareInventory/top-only" },
    ],
    "Links": { "ActiveSoftwareImage": null },
  }).drive()
  let known_candidate = parse_resource(uri, {
    "Links": {
      "SoftwareImages": [
        { "@odata.id": "/redfish/v1/UpdateService/FirmwareInventory/available" },
      ],
    },
  }).drive()
  let archive = Client::from_inventory(Map([]))
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(owner.active_software_image_uri() is Null)
  assert_true(owner.software_image_uris() is Missing)
  assert_true(owner.active_software_image(client) is Null)
  assert_true(owner.software_images(client).items is Null)
  assert_true(known_candidate.active_software_image(client) is Missing)
  assert_eq(seen, [])
}
