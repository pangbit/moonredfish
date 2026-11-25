///|
async test "modern network function assignment reads only its exact declared Port" {
  let adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/0"
  let func = adapter + "/Functions/0"
  let assigned = adapter + "/Ports/0"
  let other = "/redfish/v1/Chassis/other/NetworkAdapters/0/Ports/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let fake = Client::from_inventory(
    Map([
      (
        func,
        {
          "AssignablePhysicalNetworkPorts": [link(other), link(assigned)],
          "PhysicalNetworkPortAssignment": link(other),
          "Links": {
            "PhysicalNetworkPortAssignment": {
              "@odata.id": Json::string(assigned),
              "Id": "0",
              "LinkStatus": "LinkDown",
            },
            "PhysicalPortAssignment": link(adapter + "/LegacyPorts/0"),
            "PCIeFunction": link(adapter + "/PCIeFunctions/0"),
          },
        },
      ),
      (
        assigned,
        {
          "Id": "0",
          "LinkStatus": "LinkUp",
          "CurrentSpeedGbps": 25,
          "Metrics": link(assigned + "/Telemetry/wire"),
        },
      ),
      (other, { "Id": "0", "LinkStatus": "NoLink" }),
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
  assert_eq(owner.assigned_port_uri().value(), Some(assigned))
  assert_eq(reads, [func])
  guard owner.assigned_port(client) is Value(port) else {
    fail("expected the assigned modern Port")
  }
  assert_eq(port.resource.uri, assigned)
  assert_eq(port.link_status.value(), Some("LinkUp"))
  assert_eq(port.current_speed_gbps.value(), Some(25.0))
  assert_eq(reads, [func, assigned])
}

///|
async test "absence or explicit null of the modern assignment never invokes a fallback" {
  let func = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0"
  let port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
  let fake = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  let missing = parse_resource(func, {
    "PhysicalNetworkPortAssignment": { "@odata.id": Json::string(port) },
    "Links": { "PhysicalPortAssignment": { "@odata.id": Json::string(port) } },
    "AssignablePhysicalNetworkPorts": [{ "@odata.id": Json::string(port) }],
  }).network_device_function()
  let empty = parse_resource(func, {
    "PhysicalNetworkPortAssignment": { "@odata.id": Json::string(port) },
    "Links": { "PhysicalNetworkPortAssignment": null },
  }).network_device_function()
  assert_true(missing.assigned_port_uri() is Missing)
  assert_true(empty.assigned_port_uri() is Null)
  assert_true(missing.assigned_port(client) is Missing)
  assert_true(empty.assigned_port(client) is Null)
  assert_eq(reads, [])
}
