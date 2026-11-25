///|
async test "storage controller protocols and RAID capabilities are separate ordered lists" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "SupportedControllerProtocols": ["PCIe", "VendorHost"],
          "SupportedDeviceProtocols": ["SAS", "SATA"],
          "SupportedRAIDTypes": ["RAID1", null, "", "RAID5", "RAID1"],
          "Links": { "Drives": [{ "@odata.id": uri + "/unrequested-drive" }] },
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
  let controller = client.get(uri).storage_controller()
  assert_eq(controller.supported_controller_protocols().value(), Some(["PCIe", "VendorHost"]))
  assert_eq(controller.supported_device_protocols().value(), Some(["SAS", "SATA"]))
  assert_true(controller.supported_raid_types() is
    Value([Value("RAID1"), Null, Value(""), Value("RAID5"), Value("RAID1")]))
  assert_eq(seen, [uri])
}

///|
test "no protocol or RAID capabilities are inferred from a controller's other data" {
  let uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
  let controller = parse_resource(uri, {
    "SupportedControllerProtocols": [],
    "SupportedDeviceProtocols": null,
    "RAIDType": "RAID1",
    "StorageControllers": [{ "SupportedRAIDTypes": ["RAID5"] }],
  }).storage_controller()
  assert_eq(controller.supported_controller_protocols().value(), Some([]))
  assert_true(controller.supported_device_protocols() is Null)
  assert_true(controller.supported_raid_types() is Missing)
}
