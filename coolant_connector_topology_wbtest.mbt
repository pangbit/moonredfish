///|
async test "coolant connector names do not replace independent declared peer resources" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Supply/0"
  let rack = "/redfish/v1/Chassis/rack"
  let missing = "/redfish/v1/Chassis/unavailable"
  let cooling = "/redfish/v1/ThermalEquipment/plant/CoolingLoops/B"
  let distribution = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Id": "0",
          "CoolingLoopName": "Operator label only",
          "CoolingManagerURI": "https://cooling-manager.example.invalid",
          "Links": {
            "ConnectedChassis": [link(rack), link(missing)],
            "ConnectedCoolingLoop": link(cooling),
            "ConnectedCoolingUnit": link(distribution),
          },
        },
      ),
      (
        rack,
        { "Id": "rack", "Links": { "CoolingUnits": [link(distribution)] } },
      ),
      (
        cooling,
        {
          "Id": "B",
          "CoolingLoopType": "TCS",
          "PrimaryCoolantConnectors": link(cooling + "/Connectors"),
        },
      ),
      (
        distribution,
        {
          "Id": "A",
          "EquipmentType": "CDU",
          "Pumps": link(distribution + "/PumpRack"),
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let port = client.get_coolant_connector(owner)
  assert_eq(port.connected_chassis_links().value(), Some([rack, missing]))
  assert_eq(port.connected_cooling_loop_link().value(), Some(cooling))
  assert_eq(port.connected_cooling_unit_link().value(), Some(distribution))
  assert_eq(reads, [owner])
  let containers = port.connected_chassis(client)
  guard containers.items is Value([known]) else {
    fail("expected one readable peer chassis")
  }
  assert_eq(known.resource.uri, rack)
  assert_eq(containers.failures.length(), 1)
  assert_true(containers.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, rack, missing])
  guard port.connected_cooling_loop(client) is Value(loop_peer) &&
    port.connected_cooling_unit(client) is Value(unit_peer) else {
    fail("expected the two independently declared endpoint types")
  }
  assert_eq(loop_peer.resource.uri, cooling)
  assert_eq(loop_peer.loop_type.value(), Some("TCS"))
  assert_eq(unit_peer.resource.uri, distribution)
  assert_eq(unit_peer.equipment_type.value(), Some("CDU"))
  assert_eq(reads, [owner, rack, missing, cooling, distribution])
}

///|
async test "coolant connector null and absent peers produce no lookup" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Return/0"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let port = parse_resource(owner, {
    "CoolingLoopName": "Not a resource URI",
    "Links": { "ConnectedChassis": [], "ConnectedCoolingLoop": null },
  }).coolant_connector()
  assert_true(port.connected_chassis_links() is Value([]))
  assert_true(port.connected_cooling_loop(client) is Null)
  assert_true(port.connected_cooling_unit(client) is Missing)
  let chassis = port.connected_chassis(client)
  assert_true(chassis.items is Null && chassis.failures.is_empty())
  assert_eq(reads, [])
}
