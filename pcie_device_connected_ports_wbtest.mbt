///|
async test "PCIe devices read only their reported remote ports in declared order" {
  let device = "/redfish/v1/Chassis/rack/PCIeDevices/card"
  let first = "/redfish/v1/Fabrics/pcie/Switches/B/Ports/0"
  let unavailable = "/redfish/v1/Fabrics/pcie/Switches/B/Ports/unavailable"
  let last = "/redfish/v1/Fabrics/pcie/Switches/A/Ports/0"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let fake = Client::from_inventory(
    Map([
      (
        device,
        {
          "PCIeFunctions": link(device + "/PCIeFunctions"),
          "Links": {
            "ConnectedPCIePorts": [link(first), link(unavailable), link(last)],
            "Switch": link("/redfish/v1/Fabrics/pcie/Switches/B"),
            "Chassis": [link("/redfish/v1/Chassis/rack")],
          },
        },
      ),
      (
        first,
        {
          "Id": "0",
          "LinkStatus": "LinkUp",
          "CurrentSpeedGbps": 32,
          "Metrics": link(first + "/Telemetry"),
        },
      ),
      (last, { "Id": "0", "LinkStatus": "LinkDown", "CurrentSpeedGbps": null }),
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
  let owner = client.get(device).pcie_device()
  assert_eq(
    owner.connected_pcie_port_uris().value(),
    Some([first, unavailable, last]),
  )
  assert_eq(reads, [device])
  let inventory = owner.connected_pcie_ports(client)
  guard inventory.items is Value([a, b]) else {
    fail("expected readable remote ports")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.resource.id, b.resource.id)
  assert_eq(a.link_status.value(), Some("LinkUp"))
  assert_eq(a.current_speed_gbps.value(), Some(32.0))
  assert_eq(b.link_status.value(), Some("LinkDown"))
  assert_true(b.current_speed_gbps is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [device, first, unavailable, last])
}

///|
async test "unreported or null connected PCIe ports never fall back to other relationships" {
  let device = "/redfish/v1/Chassis/rack/PCIeDevices/card"
  let fake = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let missing = parse_resource(device, {
    "ConnectedPCIePorts": [
      { "@odata.id": "/redfish/v1/Fabrics/pcie/Switches/B/Ports/0" },
    ],
    "Links": {
      "Switch": { "@odata.id": "/redfish/v1/Fabrics/pcie/Switches/B" },
    },
  }).pcie_device()
  let unavailable = parse_resource(device, {
    "Links": { "ConnectedPCIePorts": null },
  }).pcie_device()
  assert_true(missing.connected_pcie_port_uris() is Missing)
  assert_true(unavailable.connected_pcie_port_uris() is Null)
  for owner in [missing, unavailable] {
    let inventory = owner.connected_pcie_ports(client)
    assert_true(inventory.items is Null && inventory.failures.is_empty())
  }
  assert_eq(reads, [])
}
