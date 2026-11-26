///|
async test "chassis leak detector reads preserve member order, state and electrical observations" {
  let rack = "/redfish/v1/Chassis/rack"
  let detectors = rack + "/CoolingSafety/current"
  let next = detectors + "?$skiptoken=opaque"
  let first = detectors + "/return"
  let missing = detectors + "/unavailable"
  let last = detectors + "/inlet"
  let current_source = rack + "/Sensors/leak-current"
  let voltage_source = rack + "/Sensors/leak-voltage"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        rack,
        {
          "LeakDetectors": link(detectors),
          "ThermalSubsystem": link(rack + "/ThermalSubsystem"),
        },
      ),
      (
        detectors,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (
        first,
        {
          "Id": "return",
          "LeakDetectorType": "Moisture",
          "DetectorState": "Warning",
          "Enabled": true,
          "Manufacturer": "Demo vendor",
          "Model": "Demo detector",
          "PartNumber": "DEMO-LD",
          "SKU": "DEMO-LD-SKU",
          "SparePartNumber": "DEMO-LD-SP",
          "SerialNumber": "SYNTHETIC-LD-B",
          "PhysicalContext": "LiquidOutlet",
          "PhysicalSubContext": "Output",
          "CurrentAmps": {
            "Reading": 0.125,
            "DataSourceUri": Json::string(current_source),
          },
          "Voltage": {
            "Reading": 5,
            "DataSourceUri": Json::string(voltage_source),
          },
          "SensingFrequency": 0.25,
          "Status": { "Health": "Warning" },
        },
      ),
      (
        last,
        {
          "Id": "inlet",
          "LeakDetectorType": "FloatSwitch",
          "DetectorState": "Unavailable",
          "Enabled": false,
          "Voltage": null,
          "Status": { "Health": "OK" },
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
  let chassis = client.get(rack).chassis_info()
  let inventory = chassis.leak_detectors(client)
  guard inventory.items is Value([outlet, inlet]) &&
    outlet.current_amps is Value(current) &&
    outlet.voltage_volts is Value(voltage) &&
    outlet.status is Value(outlet_health) &&
    inlet.status is Value(inlet_health) else {
    fail("expected detector inventory including reported electrical readings")
  }
  assert_eq([outlet.resource.uri, inlet.resource.uri], [first, last])
  assert_true(outlet.enabled is Value(true) && inlet.enabled is Value(false))
  assert_true(inlet.current_amps is Missing && inlet.voltage_volts is Null)
  for
    pair in [
      (outlet.detector_state, "Warning"),
      (inlet.detector_state, "Unavailable"),
      (outlet.detector_type, "Moisture"),
      (inlet.detector_type, "FloatSwitch"),
      (outlet.model, "Demo detector"),
      (outlet.manufacturer, "Demo vendor"),
      (outlet.part_number, "DEMO-LD"),
      (outlet.sku, "DEMO-LD-SKU"),
      (outlet.spare_part_number, "DEMO-LD-SP"),
      (outlet.serial_number, "SYNTHETIC-LD-B"),
      (outlet.physical_context, "LiquidOutlet"),
      (outlet.physical_sub_context, "Output"),
      (outlet_health.health, "Warning"),
      (inlet_health.health, "OK"),
    ] {
    let (field, expected) = pair
    assert_eq(field.value(), Some(expected))
  }
  assert_eq(outlet.sensing_interval_reported.value(), Some(0.25))
  assert_eq(current.reading.value(), Some(0.125))
  assert_eq(current.data_source_uri().value(), Some(current_source))
  assert_eq(voltage.reading.value(), Some(5.0))
  assert_eq(voltage.data_source_uri().value(), Some(voltage_source))
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, detectors, next, first, missing, last])
  assert_eq(client.get_leak_detector(last).resource.uri, last)
  try client.leak_detectors(chassis.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict detector inventory to raise on missing member")
  }
}

///|
async test "unreported modern detectors never fall back to the old thermal collection" {
  let rack = "/redfish/v1/Chassis/rack"
  let collection = rack + "/LeakDetectors"
  let thermal = { "@odata.id": Json::string(rack + "/ThermalSubsystem") }
  let client = Client::from_inventory(Map([(collection, { "Members": [] })]))
  let missing = parse_resource(rack, { "ThermalSubsystem": thermal })
  let unreported = parse_resource(rack, {
    "LeakDetectors": null,
    "ThermalSubsystem": thermal,
  })
  let empty = parse_resource(rack, {
    "LeakDetectors": { "@odata.id": Json::string(collection) },
  })
  assert_true(client.leak_detectors(missing) is Missing)
  assert_true(client.leak_detectors(unreported) is Null)
  assert_true(client.leak_detectors(empty) is Value([]))
  for owner in [missing, unreported, empty] {
    let result = owner.chassis_info().leak_detectors(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
}

///|
test "detector state is never synthesized from enabled, unavailable or malformed fields" {
  let path = "/redfish/v1/Chassis/rack/LeakDetectors/0"
  let no_state = parse_resource(path, { "Enabled": false }).leak_detector()
  assert_true(
    no_state.enabled is Value(false) && no_state.detector_state is Missing,
  )
  let observed = parse_resource(path, { "DetectorState": "OK", "Enabled": null }).leak_detector()
  assert_true(
    observed.detector_state is Value("OK") && observed.enabled is Null,
  )
  try parse_resource(path, { "Enabled": 0 }).leak_detector() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected malformed enabled flag to fail")
  }
}

///|
test "saved leak detector preserves its own label and zero placement" {
  let uri = "/redfish/v1/Chassis/rack/LeakDetectors/LD1"
  let detector = parse_resource(uri, {
    "Name": "Leak detector 1",
    "UserLabel": "",
    "Location": {
      "PartLocation": { "ServiceLabel": "LD-00", "LocationOrdinalValue": 0 },
      "Placement": { "RackOffset": 0, "RackOffsetUnits": "EIA_310" },
    },
  }).leak_detector()
  assert_true(detector.user_label() is Value(""))
  guard detector.location() is Value(loc) else { fail("expected detector location") }
  assert_true(loc.component.service_label is Value("LD-00"))
  assert_true(loc.component.part_location_context is Missing)
  assert_true(loc.location_ordinal_value is Value(0L))
  assert_true(loc.rack_offset is Value(0L) && loc.rack_offset_units is Value("EIA_310"))

  let absent = parse_resource(uri, { "Name": "Leak detector 1" }).leak_detector()
  assert_true(absent.user_label() is Missing && absent.location() is Missing)
  let nulls = parse_resource(uri, { "UserLabel": null, "Location": null }).leak_detector()
  assert_true(nulls.user_label() is Null && nulls.location() is Null)
  let empty = parse_resource(uri, { "Location": {} }).leak_detector()
  guard empty.location() is Value(loc) else { fail("expected an empty location object") }
  assert_true(loc.component.service_label is Missing && loc.rack_offset is Missing)
  let partial = parse_resource(uri, {
    "UserLabel": " LD-01 ", "Location": { "PartLocation": null, "PartLocationContext": "" },
  }).leak_detector()
  assert_true(partial.user_label() is Value(" LD-01 "))
  guard partial.location() is Value(loc) else { fail("expected partial location") }
  assert_true(loc.component.service_label is Null && loc.location_ordinal_value is Null)
  assert_true(loc.component.part_location_context is Value(""))
}

///|
test "saved leak reaction settings preserve text, seconds and field presence" {
  let uri = "/redfish/v1/Chassis/rack/LeakDetectors/LD1"
  let saved = parse_resource(uri, {
    "DetectorState": "OK",
    "WarningReactionType": "None",
    "CriticalReactionType": "GracefulShutdown",
    "ReactionDelaySeconds": 0,
  }).leak_detector()
  assert_true(saved.detector_state is Value("OK"))
  assert_true(saved.warning_reaction_type() is Value("None"))
  assert_true(saved.critical_reaction_type() is Value("GracefulShutdown"))
  assert_true(saved.reaction_delay_seconds() is Value(0L))

  let partial = parse_resource(uri, {
    "WarningReactionType": "FutureReaction",
    "CriticalReactionType": null,
    "ReactionDelaySeconds": 17,
  }).leak_detector()
  assert_true(partial.detector_state is Missing)
  assert_true(partial.warning_reaction_type() is Value("FutureReaction"))
  assert_true(partial.critical_reaction_type() is Null)
  assert_true(partial.reaction_delay_seconds() is Value(17L))

  let absent = parse_resource(uri, { "DetectorState": "Warning" }).leak_detector()
  assert_true(absent.warning_reaction_type() is Missing)
  assert_true(absent.critical_reaction_type() is Missing)
  assert_true(absent.reaction_delay_seconds() is Missing)
  let nulls = parse_resource(uri, {
    "WarningReactionType": null, "ReactionDelaySeconds": null,
  }).leak_detector()
  assert_true(nulls.warning_reaction_type() is Null)
  assert_true(nulls.reaction_delay_seconds() is Null)
}
