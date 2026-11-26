///|
async test "coolant connector inventory reads only advertised members, not sensor or management targets" {
  let rack = "/redfish/v1/Chassis/rack"
  let thermal = rack + "/ThermalSubsystem"
  let connectors = thermal + "/LiquidConnections/current"
  let next = connectors + "?$skiptoken=next"
  let first = connectors + "/B"
  let missing = connectors + "/unavailable"
  let last = connectors + "/A"
  let sensor = rack + "/Sensors/flow"
  let manager = "https://cooling-manager.example.invalid"
  let control = rack + "/Controls/valve-position"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "ThermalSubsystem": link(thermal) }),
      (thermal, { "CoolantConnectors": link(connectors) }),
      (
        connectors,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "B",
          "CoolantConnectorType": "Pair",
          "CoolingLoopName": "Loop demo",
          "FlowLitersPerMinute": {
            "Reading": 8.25,
            "DataSourceUri": Json::string(sensor),
          },
          "DeltaTemperatureCelsius": { "Reading": 4.5 },
          "DeltaPressurekPa": { "Reading": 12.75 },
          "HeatRemovedkW": { "Reading": 2.3 },
          "ValvePositionPercent": { "Reading": 64.5 },
          "CoolingManagerURI": Json::string(manager),
          "ValvePositionControlPercent": {
            "SetPoint": 70,
            "DataSourceUri": Json::string(control),
          },
          "Status": { "Health": "OK" },
        },
      ),
      (
        last,
        {
          "Id": "A",
          "CoolantConnectorType": "Return",
          "FlowLitersPerMinute": { "Reading": 0 },
          "DeltaTemperatureCelsius": null,
          "ValvePositionPercent": { "Reading": 0 },
          "Status": { "Health": "Warning" },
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
  guard client.thermal_subsystem(client.get(rack)) is Value(owner) else {
    fail("expected advertised subsystem")
  }
  let inventory = client.list_coolant_connectors(owner)
  guard inventory.items is Value([b, a]) &&
    b.flow_liters_per_minute is Value(flow) &&
    b.status is Value(b_status) &&
    a.status is Value(a_status) else {
    fail("expected ordered observed connectors")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(b.connector_type.value(), Some("Pair"))
  assert_eq(a.connector_type.value(), Some("Return"))
  assert_eq(b.cooling_loop_name.value(), Some("Loop demo"))
  assert_eq(b_status.health.value(), Some("OK"))
  assert_eq(a_status.health.value(), Some("Warning"))
  for
    pair in [
      (b.flow_liters_per_minute, 8.25),
      (b.delta_temperature_celsius, 4.5),
      (b.delta_pressure_kpa, 12.75),
      (b.heat_removed_kw, 2.3),
      (b.valve_position_percent, 64.5),
      (a.flow_liters_per_minute, 0.0),
      (a.valve_position_percent, 0.0),
    ] {
    let (reading, expected) = pair
    guard reading is Value(excerpt) else {
      fail("expected reported measurement")
    }
    assert_eq(excerpt.reading.value(), Some(expected))
  }
  assert_eq(flow.data_source_uri().value(), Some(sensor))
  assert_true(
    a.delta_temperature_celsius is Null && a.heat_removed_kw is Missing,
  )
  assert_true(
    b.resource.json
    is {
      "CoolingManagerURI": String(uri),
      "ValvePositionControlPercent": { "DataSourceUri": String(ctrl), .. },
      ..
    } &&
    uri == manager &&
    ctrl == control,
  )
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, thermal, connectors, next, first, missing, last])
  assert_eq(client.get_coolant_connector(last).resource.uri, last)
  try client.coolant_connectors(owner) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ =>
      fail("expected strict connector inventory to raise on the unreadable URI")
  }
}

///|
async test "connector discovery retains absent, null and advertised empty collections" {
  let thermal = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let connectors = thermal + "/CoolantConnectors"
  let client = Client::from_inventory(Map([(connectors, { "Members": [] })]))
  let absent = parse_resource(thermal, {})
  let unreported = parse_resource(thermal, { "CoolantConnectors": null })
  let empty = parse_resource(thermal, {
    "CoolantConnectors": { "@odata.id": Json::string(connectors) },
  })
  assert_true(client.coolant_connectors(absent) is Missing)
  assert_true(client.coolant_connectors(unreported) is Null)
  assert_true(client.coolant_connectors(empty) is Value([]))
  for item in [absent, unreported, empty] {
    let result = client.list_coolant_connectors(item)
    assert_true(result.items is Null && result.failures.is_empty())
  }
}

///|
test "connector identity preserves separate text fields on the selected resource" {
  let path = "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B"
  let original = parse_resource(path, {
    "Manufacturer": "Example Thermal",
    "Model": "CX-02",
    "PartNumber": "00042",
    "SparePartNumber": "00910",
    "SerialNumber": "00000087",
    "SKU": "00067-K",
    "LocationIndicatorActive": true,
  }).coolant_connector()
  assert_eq(original.manufacturer.value(), Some("Example Thermal"))
  assert_eq(original.model.value(), Some("CX-02"))
  assert_eq(original.part_number.value(), Some("00042"))
  assert_eq(original.spare_part_number.value(), Some("00910"))
  assert_eq(original.serial_number.value(), Some("00000087"))
  assert_true(original.sku() is Value("00067-K"))
  assert_true(original.location_indicator_active() is Value(true))

  let sparse = parse_resource(path, {
    "Id": "007",
    "Manufacturer": "",
    "Model": null,
    "SparePartNumber": "00910",
  }).coolant_connector()
  assert_true(sparse.manufacturer is Value("") && sparse.model is Null)
  assert_true(sparse.part_number is Missing && sparse.serial_number is Missing)
  assert_eq(sparse.spare_part_number.value(), Some("00910"))
  assert_true(sparse.sku() is Missing && sparse.location_indicator_active() is Missing)

  let off = parse_resource(path, {
    "SKU": "",
    "LocationIndicatorActive": false,
  }).coolant_connector()
  assert_true(off.sku() is Value("") && off.location_indicator_active() is Value(false))
  let unknown = parse_resource(path, {
    "SKU": null,
    "LocationIndicatorActive": null,
  }).coolant_connector()
  assert_true(unknown.sku() is Null && unknown.location_indicator_active() is Null)
}

///|
test "connector ratings stay independent of measured flow and pressure" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B"
  let measured = parse_resource(uri, {
    "FlowLitersPerMinute": { "Reading": 8.25 },
    "SupplyPressurekPa": { "Reading": 121.5 },
    "RatedFlowPressurekPa": null,
    "RatedPressurekPa": 0,
  }).coolant_connector()
  assert_true(measured.rated_flow_liters_per_minute is Missing)
  assert_true(measured.rated_flow_pressure_kpa is Null)
  assert_true(measured.rated_pressure_kpa is Value(0.0))

  let rated = parse_resource(uri, {
    "RatedFlowLitersPerMinute": 0,
    "RatedFlowPressurekPa": 135.75,
  }).coolant_connector()
  assert_true(rated.rated_flow_liters_per_minute is Value(0.0))
  assert_true(rated.rated_flow_pressure_kpa is Value(135.75))
  assert_true(rated.rated_pressure_kpa is Missing)
  assert_true(rated.flow_liters_per_minute is Missing)
  assert_true(rated.supply_pressure_kpa is Missing && rated.return_pressure_kpa is Missing)
}

///|
test "connector supply and return excerpts retain their own reading states" {
  let path = "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B"
  let connector = parse_resource(path, {
    "SupplyPressurekPa": { "Reading": 35.5, "DataSourceUri": "/redfish/v1/Chassis/rack/Sensors/supply" },
    "ReturnPressurekPa": { "Reading": 0 },
    "ReturnTemperatureCelsius": null,
    "SupplyTemperatureControlCelsius": { "SetPoint": 19 },
    "ReturnTemperatureControlCelsius": { "SetPoint": 21 },
  }).coolant_connector()
  guard connector.supply_pressure_kpa is Value(supply) &&
    connector.return_pressure_kpa is Value(outflow) else {
    fail("expected separate pressure excerpts")
  }
  assert_eq(supply.reading.value(), Some(35.5))
  assert_eq(supply.data_source_uri().value(), Some("/redfish/v1/Chassis/rack/Sensors/supply"))
  assert_eq(outflow.reading.value(), Some(0.0))
  assert_true(connector.delta_pressure_kpa is Missing)
  assert_true(connector.supply_temperature_celsius is Missing)
  assert_true(connector.return_temperature_celsius is Null)
  let sparse = parse_resource(path, {
    "SupplyPressurekPa": null,
    "SupplyTemperatureCelsius": { "Reading": null },
    "ReturnTemperatureCelsius": {},
  }).coolant_connector()
  assert_true(sparse.supply_pressure_kpa is Null && sparse.return_pressure_kpa is Missing)
  guard sparse.supply_temperature_celsius is Value(intake) &&
    sparse.return_temperature_celsius is Value(exhaust) else {
    fail("expected both temperature excerpts")
  }
  assert_true(intake.reading is Null && exhaust.reading is Missing)
}

///|
test "connector measurements reject non-numeric readings without using a configured setpoint" {
  let path = "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B"
  let missing = parse_resource(path, {
    "ValvePositionControlPercent": { "SetPoint": 70 },
  }).coolant_connector()
  assert_true(missing.valve_position_percent is Missing)
  try
    parse_resource(path, { "ValvePositionPercent": { "Reading": "70" } }).coolant_connector()
  catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected invalid measured valve position to fail")
  }
}
