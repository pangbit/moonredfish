///|
async test "declared reservoirs preserve pagination and independent capacity and level states" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
  let collection = owner + "/Vessels"
  let next = collection + "?$skiptoken=second"
  let first = collection + "/B"
  let unavailable = collection + "/unavailable"
  let last = collection + "/A"
  let level = owner + "/Sensors/level"
  let pressure = owner + "/Sensors/pressure"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (owner, { "Reservoirs": link(collection) }),
      (
        collection,
        {
          "Members": [link(first), link(unavailable)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "B",
          "ReservoirType": "Inline",
          "Manufacturer": "Demo Cooling",
          "Model": "Tank-L",
          "PartNumber": "DEMO-TANK",
          "SerialNumber": "DEMO-TANK-B",
          "PhysicalContext": "LiquidInlet",
          "CapacityLiters": 47.25,
          "FluidLevelPercent": {
            "Reading": 36.5,
            "DataSourceUri": Json::string(level),
          },
          "FluidLevelStatus": "Warning",
          "InternalPressurekPa": {
            "Reading": 0,
            "DataSourceUri": Json::string(pressure),
          },
          "Status": { "Health": "OK" },
          "Assembly": link(first + "/Parts"),
          "Filters": link(first + "/Filters"),
        },
      ),
      (last, { "Id": "A", "CapacityLiters": 0, "FluidLevelPercent": null }),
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
  let unit = client.get_cooling_unit(owner)
  assert_eq(reads, [owner])
  let inventory = unit.reservoirs(client)
  guard inventory.items is Value([b, a]) &&
    b.fluid_level_percent is Value(fluid) &&
    b.internal_pressure_kpa is Value(internal) &&
    b.status is Value(health) else {
    fail("expected both readable reservoirs and reported samples")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(b.reservoir_type.value(), Some("Inline"))
  assert_eq(b.manufacturer.value(), Some("Demo Cooling"))
  assert_eq(b.model.value(), Some("Tank-L"))
  assert_eq(b.part_number.value(), Some("DEMO-TANK"))
  assert_eq(b.serial_number.value(), Some("DEMO-TANK-B"))
  assert_eq(b.physical_context.value(), Some("LiquidInlet"))
  assert_eq(b.capacity_liters.value(), Some(47.25))
  assert_eq(fluid.reading.value(), Some(36.5))
  assert_eq(fluid.data_source_uri().value(), Some(level))
  assert_eq(b.fluid_level_status.value(), Some("Warning"))
  assert_eq(internal.reading.value(), Some(0.0))
  assert_eq(internal.data_source_uri().value(), Some(pressure))
  assert_eq(health.health.value(), Some("OK"))
  assert_eq(a.capacity_liters.value(), Some(0.0))
  assert_true(
    a.fluid_level_percent is Null && a.internal_pressure_kpa is Missing,
  )
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [owner, collection, next, first, unavailable, last])
  assert_eq(client.get_reservoir(last).resource.uri, last)
}

///|
async test "missing null and empty reservoir collections do not infer any members" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
  let empty = owner + "/Vessels"
  let snapshot = Client::from_inventory(Map([(empty, { "Members": [] })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  for
    json in [
      ({} : Json),
      { "Reservoirs": null },
      { "Reservoirs": { "@odata.id": Json::string(empty) } },
    ] {
    let result = parse_resource(owner, json).cooling_unit().reservoirs(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_eq(reads, [empty])
}

///|
test "reservoir parser does not coerce level status, capacity or a sensor excerpt" {
  let path = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/B"
  for
    json in [
      ({ "CapacityLiters": "47.25" } : Json),
      { "FluidLevelStatus": { "Health": "Warning" } },
      { "InternalPressurekPa": 0 },
    ] {
    try parse_resource(path, json).reservoir() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected invalid reservoir property")
    }
  }
}
