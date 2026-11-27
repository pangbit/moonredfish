///|
test "saved controller references retain duplicates, unavailable slots and the declared source" {
  let owner = "/redfish/v1/PCIeFunctions/F"
  let array = "/redfish/v1/Storage/S"
  let unit = "/redfish/v1/Storage/S/Controllers/B"
  let slot = array + "#/StorageControllers/1"
  let link = (s : String) => ({ "@odata.id": Json::string(s) } : Json)
  let function : Json = {
    "@odata.type": "#PCIeFunction.PCIeFunction",
    "Links": {
      "StorageControllers": [
        link(slot), link(array + "#/StorageControllers/2"), link(unit),
        link(array + "#/StorageControllers/3"), link(slot), null, link(array),
      ],
      "Drives": [link("/redfish/v1/Drives/only")],
    },
  }
  let records = Map([
    (owner, function),
    (array, { "@odata.type": "#Storage.Storage", "StorageControllers": [
      { "Model": 7 }, { "MemberId": "0", "FirmwareVersion": null }, null,
    ] }),
    (unit, { "@odata.type": "#StorageController.StorageController", "Model": "B" }),
  ])
  let embedded = "\"\{slot}\" | embedded MemberId=\"0\" Model=missing FirmwareVersion=null"
  assert_eq(saved_pcie_controllers(records, owner), [
    embedded,
    "\"\{array}#/StorageControllers/2\" | unknown (null array or slot)",
    "\"\{unit}\" | standalone Model=\"B\" FirmwareVersion=missing",
    "\"\{array}#/StorageControllers/3\" | unknown (slot not captured)",
    embedded,
    "unknown (no declared @odata.id)",
    "\"\{array}\" | unknown (expected StorageController)",
  ])
}

///|
test "absent null and empty association lists stay distinct" {
  let owner = "/redfish/v1/PCIeFunctions/F"
  for (links, expected) in ([
    ({ "Drives": [] }, "not reported"),
    ({ "StorageControllers": null }, "null"),
    ({ "StorageControllers": [] }, "[]"),
  ] : Array[(Json, String)]) {
    let body : Json = { "@odata.type": "#PCIeFunction.PCIeFunction", "Links": links }
    assert_eq(saved_pcie_controllers(Map([(owner, body)]), owner), [
      "Links.StorageControllers: " + expected,
    ])
  }
}
