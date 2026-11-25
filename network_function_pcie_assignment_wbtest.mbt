///|
async test "a network function's PCIe association keeps the distinct full URI and reads only that resource" {
  let func = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0"
  let pcie = "/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"
  let other = "/redfish/v1/Chassis/bay/PCIeDevices/card/PCIeFunctions/0"
  let port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let fake = Client::from_inventory(
    Map([
      (
        func,
        {
          "Id": "0",
          "PCIeFunction": link(other),
          "Links": {
            "PCIeFunction": link(pcie),
            "PhysicalNetworkPortAssignment": link(port),
          },
        },
      ),
      (
        pcie,
        {
          "Id": "0",
          "DeviceClass": "NetworkController",
          "FunctionId": 0,
          "Links": {
            "NetworkDeviceFunctions": [link(func)],
            "Drives": [link("/redfish/v1/Drives/unrequested")],
          },
        },
      ),
      (other, { "Id": "0", "DeviceClass": "MassStorageController" }),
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
  let owner = client.get_network_device_function(func)
  assert_eq(owner.pcie_function_uri().value(), Some(pcie))
  assert_eq(reads, [func])
  guard owner.pcie_function(client) is Value(target) else {
    fail("expected the explicitly associated PCIe function")
  }
  assert_eq(target.resource.uri, pcie)
  assert_eq(target.resource.id, owner.resource.id)
  assert_eq(target.device_class.value(), Some("NetworkController"))
  assert_eq(target.function_id.value(), Some(0))
  assert_eq(reads, [func, pcie])
}

///|
async test "missing or null PCIe assignment does not fall back to top-level declarations" {
  let func = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0"
  let pcie = "/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"
  let fake = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(func, {
    "PCIeFunction": { "@odata.id": Json::string(pcie) },
  }).network_device_function()
  let empty = parse_resource(func, { "Links": { "PCIeFunction": null } }).network_device_function()
  assert_true(absent.pcie_function_uri() is Missing)
  assert_true(empty.pcie_function_uri() is Null)
  assert_true(absent.pcie_function(client) is Missing)
  assert_true(empty.pcie_function(client) is Null)
  assert_eq(reads, [])
}
