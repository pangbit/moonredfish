///|
async test "PCIe network function associations are ordered direct links with partial failures" {
  let owner = "/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"
  let first = "/redfish/v1/Chassis/rack/NetworkAdapters/A/Functions/0"
  let unavailable = "/redfish/v1/Chassis/rack/NetworkAdapters/A/Functions/unavailable"
  let last = "/redfish/v1/Chassis/rack/NetworkAdapters/B/Functions/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Links": {
            "NetworkDeviceFunctions": [
              link(first),
              link(unavailable),
              link(last),
            ],
            "Drives": [link("/redfish/v1/Drives/unrequested")],
            "EthernetInterfaces": [
              link("/redfish/v1/Chassis/rack/EthernetInterfaces/0"),
            ],
          },
        },
      ),
      (
        first,
        {
          "Id": "0",
          "NetDevFuncType": "Ethernet",
          "Links": { "PCIeFunction": link(owner) },
          "Metrics": link(first + "/Telemetry/live"),
        },
      ),
      (last, { "Id": "0", "NetDevFuncType": "InfiniBand" }),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let pcie = client.get(owner).pcie_function()
  assert_eq(
    pcie.network_device_function_uris().value(),
    Some([first, unavailable, last]),
  )
  assert_eq(reads, [owner])
  let result = pcie.network_device_functions(client)
  guard result.items is Value([a, b]) else {
    fail("expected readable functions in declared order")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.resource.id, b.resource.id)
  assert_eq(a.technology.value(), Some("Ethernet"))
  assert_eq(b.technology.value(), Some("InfiniBand"))
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, first, unavailable, last])
}

///|
async test "unreported, null and empty PCIe link arrays never probe an adapter collection" {
  let owner = "/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(owner, {
    "NetworkDeviceFunctions": {
      "@odata.id": "/redfish/v1/Chassis/rack/NetworkAdapters/A/Functions",
    },
  }).pcie_function()
  let explicit = parse_resource(owner, {
    "Links": { "NetworkDeviceFunctions": null },
  }).pcie_function()
  let empty = parse_resource(owner, {
    "Links": { "NetworkDeviceFunctions": [] },
  }).pcie_function()
  assert_true(absent.network_device_function_uris() is Missing)
  assert_true(explicit.network_device_function_uris() is Null)
  assert_true(empty.network_device_function_uris() is Value([]))
  for pcie in [absent, explicit, empty] {
    let result = pcie.network_device_functions(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [])
}
