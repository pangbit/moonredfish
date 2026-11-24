///|
async test "a host PCIe function retains its readable drives around a missing drive URI" {
  let system = "/redfish/v1/Systems/node"
  let device = "/redfish/v1/Chassis/rack/PCIeDevices/card"
  let functions = device + "/PCIeFunctions"
  let function = functions + "/0"
  let unavailable_function = functions + "/unavailable"
  let bay = "/redfish/v1/Chassis/rack/Drives/"
  let first = bay + "disk1"
  let missing = bay + "unavailable"
  let last = bay + "disk0"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let client = Client::from_inventory(
    Map([
      (system, { "PCIeDevices": [link(device)] }),
      (device, { "PCIeFunctions": link(functions) }),
      (functions, { "Members": [link(unavailable_function), link(function)] }),
      (
        function,
        {
          "Id": "0",
          "Links": { "Drives": [link(first), link(missing), link(last)] },
        },
      ),
      (
        first,
        { "Id": "disk1", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 },
      ),
      (
        last,
        { "Id": "disk0", "CapacityBytes": 536870912, "BlockSizeBytes": 512 },
      ),
    ]),
  )
  let host = client.get(system).system_info()
  guard host.pcie_devices(client).items is Value([card]) else {
    fail("expected the advertised device")
  }
  try client.pcie_functions(card.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("strict function discovery should raise the member error")
  }
  let siblings = card.pcie_functions(client)
  assert_eq(siblings.failures.length(), 1)
  assert_true(
    siblings.failures.get(unavailable_function) is Some(HttpStatus(404)),
  )
  guard siblings.items is Value([func]) else {
    fail("expected the advertised function")
  }
  assert_eq(func.resource.uri, function)
  let result = func.drives(client)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  guard result.items is Value([a, b]) else { fail("expected two drives") }
  assert_eq(a.resource.uri, first)
  assert_eq(a.capacity_bytes.value(), Some(1073741824.0))
  assert_eq(a.block_size_bytes().value(), Some(4096L))
  assert_eq(b.resource.uri, last)
  assert_eq(b.capacity_bytes.value(), Some(536870912.0))
  assert_eq(b.block_size_bytes().value(), Some(512L))
}

///|
async test "a function without drive links makes no member reads" {
  let snapshot = Client::from_inventory({})
  let calls : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      calls.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let uri = "/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"
  let bodies : Array[Json] = [
    {},
    { "Links": null },
    {
      "Links": {
        "PCIeDevice": {
          "@odata.id": "/redfish/v1/Chassis/rack/PCIeDevices/card",
        },
      },
    },
    { "Links": { "Drives": null } },
    { "Links": { "Drives": [] } },
  ]
  for body in bodies {
    let result = parse_resource(uri, body).pcie_function().drives(client)
    assert_true(result.items is Null)
    assert_true(result.failures.is_empty())
  }
  assert_true(calls.is_empty())
}
