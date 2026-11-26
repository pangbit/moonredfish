///|
async test "advertised pumps retain their own measured speed and pressure and skip control sources" {
  let rack = "/redfish/v1/Chassis/rack"
  let thermal = rack + "/ThermalSubsystem"
  let pumps = thermal + "/CoolingPumps/current"
  let page2 = pumps + "?$skiptoken=next"
  let first = pumps + "/B"
  let missing = pumps + "/unavailable"
  let last = pumps + "/A"
  let pressure_sensor = rack + "/Sensors/pump-pressure"
  let speed_sensor = rack + "/Sensors/pump-speed"
  let control_source = rack + "/Controls/pump-speed"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "ThermalSubsystem": link(thermal) }),
      (thermal, { "Pumps": link(pumps) }),
      (
        pumps,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(page2),
        },
      ),
      (page2, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "B",
          "PumpType": "Liquid",
          "Model": "Demo primary pump",
          "Manufacturer": "Demo vendor",
          "PartNumber": "DEMO-PUMP",
          "SparePartNumber": "DEMO-PUMP-SP",
          "SerialNumber": "SYNTHETIC-PUMP-B",
          "PhysicalContext": "CoolingSubsystem",
          "FirmwareVersion": "2.2",
          "ServiceHours": 420.25,
          "InletPressurekPa": {
            "Reading": 156.25,
            "DataSourceUri": Json::string(pressure_sensor),
          },
          "PumpSpeedPercent": {
            "Reading": 72.5,
            "SpeedRPM": 1200,
            "DataSourceUri": Json::string(speed_sensor),
          },
          "SpeedControlPercent": {
            "SetPoint": 80,
            "DataSourceUri": Json::string(control_source),
          },
          "Status": { "Health": "OK" },
        },
      ),
      (
        last,
        {
          "Id": "A",
          "PumpType": "Compressor",
          "PumpSpeedPercent": { "Reading": 0 },
          "InletPressurekPa": null,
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
  guard client.thermal_subsystem(client.get(rack)) is Value(subsystem) else {
    fail("expected advertised thermal subsystem")
  }
  let inventory = client.list_pumps(subsystem)
  guard inventory.items is Value([b, a]) &&
    b.speed_percent is Value(speed) &&
    b.inlet_pressure_kpa is Value(pressure) &&
    a.speed_percent is Value(stopped) &&
    a.status is Value(health) else {
    fail("expected ordered pump measurements")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(speed.reading.value(), Some(72.5))
  assert_eq(speed.data_source_uri().value(), Some(speed_sensor))
  assert_eq(b.speed_rpm().value(), Some(1200.0))
  assert_true(a.speed_rpm() is Missing)
  assert_eq(pressure.reading.value(), Some(156.25))
  assert_eq(pressure.data_source_uri().value(), Some(pressure_sensor))
  assert_eq(stopped.reading.value(), Some(0.0))
  assert_true(a.service_hours is Missing && a.inlet_pressure_kpa is Null)
  assert_eq(a.pump_type.value(), Some("Compressor"))
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(b.service_hours.value(), Some(420.25))
  for
    pair in [
      (b.pump_type, "Liquid"),
      (b.model, "Demo primary pump"),
      (b.manufacturer, "Demo vendor"),
      (b.part_number, "DEMO-PUMP"),
      (b.spare_part_number, "DEMO-PUMP-SP"),
      (b.serial_number, "SYNTHETIC-PUMP-B"),
      (b.physical_context, "CoolingSubsystem"),
      (b.firmware_version, "2.2"),
    ] {
    let (field, expected) = pair
    assert_eq(field.value(), Some(expected))
  }
  assert_true(b.resource.json is { "SpeedControlPercent": Object(_), .. })
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, thermal, pumps, page2, first, missing, last])
  assert_eq(client.get_pump(last).resource.uri, last)
  try client.pumps(subsystem) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict pump discovery to fail")
  }
}

///|
async test "pump links preserve absent, null and empty discovery" {
  let thermal = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let pumps = thermal + "/Pumps"
  let client = Client::from_inventory(Map([(pumps, { "Members": [] })]))
  let missing = parse_resource(thermal, {})
  let unreported = parse_resource(thermal, { "Pumps": null })
  let empty = parse_resource(thermal, {
    "Pumps": { "@odata.id": Json::string(pumps) },
  })
  assert_true(client.pumps(missing) is Missing)
  assert_true(client.pumps(unreported) is Null)
  assert_true(client.pumps(empty) is Value([]))
  for owner in [missing, unreported, empty] {
    let result = client.list_pumps(owner)
    assert_true(result.items is Null && result.failures.is_empty())
  }
}

///|
test "pump readings reject malformed numbers but allow explicitly unavailable measurements" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Pumps/B"
  let pump = parse_resource(uri, { "PumpSpeedPercent": { "Reading": null } }).pump()
  guard pump.speed_percent is Value(excerpt) else {
    fail("expected advertised excerpt")
  }
  assert_true(excerpt.reading is Null)
  try
    parse_resource(uri, { "InletPressurekPa": { "Reading": "12" } }).pump()
  catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected invalid pressure to fail")
  }
}

///|
test "saved pump keeps its own asset labels and placement" {
  let uri = "/redfish/v1/ThermalEquipment/CDUs/U1/Pumps/P1"
  let pump = parse_resource(uri, {
    "AssetTag": "00073", "UserLabel": "",
    "Location": {
      "PartLocation": { "ServiceLabel": "P-00", "LocationOrdinalValue": 0 },
      "PartLocationContext": "", "Placement": { "RackOffset": 0, "RackOffsetUnits": "EIA_310" },
    },
  }).pump()
  assert_true(pump.asset_tag() is Value("00073") && pump.user_label() is Value(""))
  guard pump.location() is Value(loc) else { fail("missing saved pump location") }
  assert_true(loc.component.service_label is Value("P-00") && loc.component.part_location_context is Value(""))
  assert_true(loc.location_ordinal_value is Value(0L) && loc.rack_offset is Value(0L))
  assert_true(loc.rack_offset_units is Value("EIA_310"))

  let absent = parse_resource(uri, { "Name": "Pump A" }).pump()
  assert_true(absent.asset_tag() is Missing && absent.user_label() is Missing && absent.location() is Missing)
  let nulls = parse_resource(uri, { "AssetTag": null, "UserLabel": null, "Location": null }).pump()
  assert_true(nulls.asset_tag() is Null && nulls.user_label() is Null && nulls.location() is Null)
  let partial = parse_resource(uri, { "AssetTag": "", "Location": { "Placement": null } }).pump()
  assert_true(partial.asset_tag() is Value("") && partial.user_label() is Missing)
  guard partial.location() is Value(loc) else { fail("missing partial pump location") }
  assert_true(loc.location_ordinal_value is Missing && loc.rack_offset is Null)
}

///|
test "pump reports production time, hardware revision and indicator state independently" {
  let uri = "/redfish/v1/ThermalEquipment/CDUs/U1/Pumps/P1"
  let timestamp = "2024-02-29T06:07:08.1200-03:30"
  let pump = parse_resource(uri, {
    "ProductionDate": Json::string(timestamp),
    "Version": "0003-Rev.C",
    "FirmwareVersion": "FW-7.2",
    "LocationIndicatorActive": false,
  }).pump()
  assert_eq(pump.production_date().value(), Some(timestamp))
  assert_eq(pump.hardware_version().value(), Some("0003-Rev.C"))
  assert_eq(pump.firmware_version.value(), Some("FW-7.2"))
  assert_true(pump.location_indicator_active() is Value(false))

  let firmware_only = parse_resource(uri, { "FirmwareVersion": "FW-7.2" }).pump()
  assert_true(firmware_only.hardware_version() is Missing)
  assert_true(firmware_only.production_date() is Missing)
  assert_true(firmware_only.location_indicator_active() is Missing)
  let hardware_only = parse_resource(uri, {
    "Version": "", "LocationIndicatorActive": true,
  }).pump()
  assert_true(hardware_only.hardware_version() is Value(""))
  assert_true(hardware_only.firmware_version is Missing)
  assert_true(hardware_only.location_indicator_active() is Value(true))

  let nulls = parse_resource(uri, {
    "ProductionDate": null, "Version": null, "LocationIndicatorActive": null,
  }).pump()
  assert_true(nulls.production_date() is Null)
  assert_true(nulls.hardware_version() is Null)
  assert_true(nulls.location_indicator_active() is Null)
}
