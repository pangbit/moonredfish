///|
async test "PCIe slots report installed and empty device locations without inferring occupancy" {
  let system = "/redfish/v1/Systems/node"
  let card = "/redfish/v1/Chassis/rack/PCIeDevices/card"
  let empty = "/redfish/v1/Chassis/rack/PCIeDevices/empty-slot"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let fake = Client::from_inventory(
    Map([
      (system, { "PCIeDevices": [link(card), link(empty)] }),
      (
        card,
        {
          "Id": "card",
          "Status": { "State": "Enabled" },
          "PCIeInterface": {
            "PCIeType": "Gen4",
            "LanesInUse": 8,
            "MaxLanes": 16,
          },
          "Slot": {
            "Location": { "PartLocation": { "ServiceLabel": "SLOT 1" } },
            "SlotType": "FullLength",
            "PCIeType": "Gen5",
            "Lanes": 16,
            "LaneSplitting": "Bifurcated",
            "HotPluggable": false,
          },
          "Links": { "Chassis": [link("/redfish/v1/Chassis/rack")] },
        },
      ),
      (
        empty,
        {
          "Id": "empty-slot",
          "Status": { "State": "Absent" },
          "Slot": {
            "Location": { "PartLocation": { "ServiceLabel": "SLOT 2" } },
            "SlotType": "LowProfile",
            "PCIeType": "Gen4",
            "Lanes": 8,
            "HotPluggable": null,
          },
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let owner = client.get(system).system_info()
  guard owner.pcie_devices(client).items is Value([a, b]) &&
    a.slot() is Value(installed) &&
    b.slot() is Value(unoccupied) &&
    a.pcie_interface is Value(connection) else {
    fail("expected existing device and reported empty slot")
  }
  assert_eq([a.resource.uri, b.resource.uri], [card, empty])
  assert_eq(a.status.value().unwrap().state.value(), Some("Enabled"))
  assert_eq(b.status.value().unwrap().state.value(), Some("Absent"))
  assert_eq(installed.service_label.value(), Some("SLOT 1"))
  assert_eq(installed.slot_type.value(), Some("FullLength"))
  assert_eq(installed.pcie_type.value(), Some("Gen5"))
  assert_eq(installed.lanes.value(), Some(16L))
  assert_eq(installed.lane_splitting.value(), Some("Bifurcated"))
  assert_eq(installed.hot_pluggable.value(), Some(false))
  assert_eq(connection.pcie_type.value(), Some("Gen4"))
  assert_eq(connection.lanes_in_use.value(), Some(8))
  assert_eq(unoccupied.service_label.value(), Some("SLOT 2"))
  assert_eq(unoccupied.slot_type.value(), Some("LowProfile"))
  assert_eq(unoccupied.pcie_type.value(), Some("Gen4"))
  assert_eq(unoccupied.lanes.value(), Some(8L))
  assert_true(
    unoccupied.hot_pluggable is Null && unoccupied.lane_splitting is Missing,
  )
  assert_true(b.pcie_interface is Missing)
  assert_eq(reads, [system, card, empty])
}

///|
test "PCIe Slot preserves presence and optional validation without changing existing device data" {
  let path = "/redfish/v1/Chassis/rack/PCIeDevices/card"
  assert_true(parse_resource(path, {}).pcie_device().slot() is Missing)
  assert_true(
    parse_resource(path, { "Slot": null }).pcie_device().slot() is Null,
  )
  guard parse_resource(path, { "Slot": { "Location": null, "Lanes": 0 } })
    .pcie_device()
    .slot()
    is Value(slot) else {
    fail("expected independently reported lane capacity and location")
  }
  assert_eq(slot.lanes.value(), Some(0L))
  assert_true(slot.service_label is Null && slot.hot_pluggable is Missing)
  let card = parse_resource(path, {
    "Slot": { "Lanes": 2.5 },
    "Model": "Demo board",
  }).pcie_device()
  assert_eq(card.model.value(), Some("Demo board"))
  try card.slot() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a fractional slot lane count to fail independently")
  }
}
