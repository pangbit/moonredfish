///|
async test "drive PCIe and network function declarations read disjoint roles" {
  let disk = "/redfish/v1/Chassis/rack/Drives/0"
  let first = "/redfish/v1/Chassis/rack/PCIeDevices/card/Functions/0"
  let unavailable = "/redfish/v1/Chassis/rack/PCIeDevices/card/Functions/unavailable"
  let second = "/redfish/v1/Chassis/rack/PCIeDevices/card/Functions/1"
  let net = "/redfish/v1/Chassis/rack/NetworkAdapters/card/Functions/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        disk,
        {
          "Links": {
            "PCIeFunctions": [link(first), link(unavailable), link(second)],
            "NetworkDeviceFunctions": [link(net)],
            "Endpoints": [link("/redfish/v1/Fabrics/unused/Endpoints/0")],
          },
        },
      ),
      (
        first,
        {
          "Id": "0",
          "ClassCode": "0x010802",
          "Links": {
            "NetworkDeviceFunctions": [
              link("/redfish/v1/NetworkAdapters/unused/Functions/0"),
            ],
          },
        },
      ),
      (second, { "Id": "1", "Status": { "Health": "Warning" } }),
      (
        net,
        {
          "Id": "0",
          "NetDevFuncType": "Ethernet",
          "DeviceEnabled": false,
          "Metrics": link(net + "/Telemetry"),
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
  let device = client.get(disk).drive()
  assert_eq(
    device.pcie_function_uris().value(),
    Some([first, unavailable, second]),
  )
  assert_eq(device.network_device_function_uris().value(), Some([net]))
  assert_eq(seen, [disk])
  let pcie = device.pcie_functions(client)
  guard pcie.items is Value([a, b]) else {
    fail("expected readable PCIe functions in source order")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.class_code.value(), Some("0x010802"))
  assert_eq(b.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(pcie.failures.length(), 1)
  assert_true(pcie.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(seen, [disk, first, unavailable, second])
  let nic = device.network_device_functions(client)
  guard nic.items is Value([n]) else {
    fail("expected only the drive's own directly declared network function")
  }
  assert_eq(n.resource.uri, net)
  assert_eq(n.resource.id, a.resource.id)
  assert_eq(n.technology.value(), Some("Ethernet"))
  assert_eq(n.device_enabled.value(), Some(false))
  assert_true(nic.failures.is_empty())
  assert_eq(seen, [disk, first, unavailable, second, net])
}

///|
async test "missing drive function links do not fall back to endpoints or top-level fields" {
  let device = parse_resource("/redfish/v1/Chassis/rack/Drives/0", {
    "PCIeFunctions": [
      { "@odata.id": "/redfish/v1/Chassis/rack/PCIeDevices/card/Functions/0" },
    ],
    "Links": {
      "NetworkDeviceFunctions": null,
      "Endpoints": [{ "@odata.id": "/redfish/v1/Fabrics/unused/Endpoints/0" }],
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
  assert_true(device.pcie_function_uris() is Missing)
  assert_true(device.network_device_function_uris() is Null)
  assert_true(device.pcie_functions(client).items is Null)
  assert_true(device.network_device_functions(client).items is Null)
  assert_eq(seen, [])
}
