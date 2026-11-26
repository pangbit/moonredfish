///|
async test "battery inventory retains readable members across pages and preserves reported units" {
  let rack = "/redfish/v1/Chassis/rack"
  let power = rack + "/PowerSubsystem"
  let batteries = power + "/EnergyStorage"
  let page2 = batteries + "?$skiptoken=opaque-2"
  let first = batteries + "/B"
  let missing = batteries + "/unavailable"
  let last = batteries + "/A"
  let sensor = rack + "/Sensors/battery-health"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "PowerSubsystem": link(power) }),
      (power, { "Batteries": link(batteries) }),
      (
        batteries,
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
          "BatteryChemistryType": "LithiumIon",
          "EnergyStorageType": "Battery",
          "ChargeState": "Charging",
          "CapacityActualAmpHours": 6.75,
          "CapacityActualWattHours": 81,
          "CapacityRatedAmpHours": 8,
          "CapacityRatedWattHours": 96,
          "NominalOutputVoltage": 12,
          "MaxChargeVoltage": 13.5,
          "MaxChargeRateAmps": 1.75,
          "MaxDischargeRateAmps": 5.5,
          "StateOfHealthPercent": {
            "Reading": 84.5,
            "DataSourceUri": Json::string(sensor),
          },
          "Status": { "Health": "OK" },
        },
      ),
      (
        last,
        {
          "Id": "A",
          "EnergyStorageType": "Supercapacitor",
          "ChargeState": "Idle",
          "CapacityActualWattHours": 0,
          "CapacityRatedWattHours": null,
          "StateOfHealthPercent": { "Reading": null },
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
  guard client.power_subsystem(client.get(rack)) is Value(subsystem) else {
    fail("expected advertised power subsystem")
  }
  let inventory = client.list_batteries(subsystem)
  guard inventory.items is Value([b, a]) else { fail("expected two batteries") }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq([b.charge_state.value(), a.charge_state.value()], [
    Some("Charging"),
    Some("Idle"),
  ])
  assert_eq(b.chemistry_type.value(), Some("LithiumIon"))
  assert_true(
    a.chemistry_type is Missing && a.capacity_rated_watt_hours is Null,
  )
  assert_eq(a.energy_storage_type.value(), Some("Supercapacitor"))
  assert_eq(a.capacity_actual_watt_hours.value(), Some(0.0))
  for
    pair in [
      (b.capacity_actual_amp_hours, 6.75),
      (b.capacity_actual_watt_hours, 81.0),
      (b.capacity_rated_amp_hours, 8.0),
      (b.capacity_rated_watt_hours, 96.0),
      (b.nominal_output_voltage_volts, 12.0),
      (b.max_charge_voltage_volts, 13.5),
      (b.max_charge_rate_amps, 1.75),
      (b.max_discharge_rate_amps, 5.5),
    ] {
    let (value, expected) = pair
    assert_eq(value.value(), Some(expected))
  }
  guard b.state_of_health_percent is Value(healthy) &&
    a.state_of_health_percent is Value(unknown) &&
    a.status is Value(status) else {
    fail("expected reported health metadata")
  }
  assert_eq(healthy.reading.value(), Some(84.5))
  assert_eq(healthy.data_source_uri().value(), Some(sensor))
  assert_true(unknown.reading is Null)
  assert_eq(status.health.value(), Some("Warning"))
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, power, batteries, page2, first, missing, last])
  assert_eq(client.get_battery(last).resource.uri, last)
  try client.batteries(subsystem) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the strict reader to raise on a missing member")
  }
}

///|
async test "battery collection absent and null require no reads while an advertised empty collection is valid" {
  let power = "/redfish/v1/Chassis/rack/PowerSubsystem"
  let batteries = power + "/Batteries"
  let snapshot = Client::from_inventory(Map([(batteries, { "Members": [] })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let missing = parse_resource(power, {})
  let null_owner = parse_resource(power, { "Batteries": null })
  assert_true(client.batteries(missing) is Missing)
  assert_true(client.batteries(null_owner) is Null)
  for owner in [missing, null_owner] {
    let collection = client.list_batteries(owner)
    assert_true(collection.items is Null && collection.failures.is_empty())
  }
  assert_true(reads.is_empty())
  let present = parse_resource(power, {
    "Batteries": { "@odata.id": Json::string(batteries) },
  })
  assert_true(client.batteries(present) is Value([]))
  assert_eq(reads, [batteries])
}

///|
test "battery resource rejects selected malformed measurements rather than inferring state" {
  let uri = "/redfish/v1/Chassis/rack/PowerSubsystem/Batteries/A"
  for
    body in [
      ({ "ChargeState": false } : Json),
      { "CapacityActualAmpHours": "6" },
      { "StateOfHealthPercent": { "Reading": [] } },
    ] {
    try parse_resource(uri, body).battery() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed battery resource to fail")
    }
  }
}

///|
test "battery identity comes from each saved pack and keeps string presence" {
  let uri = "/redfish/v1/Chassis/demo/PowerSubsystem/Batteries"
  let pack = parse_resource(uri + "/A", {
    "Manufacturer": " Demo Battery Works ", "Model": "CellPack-02",
    "PartNumber": "0007-PN", "SparePartNumber": "0009-SP", "SerialNumber": "000012-SYN",
    "CapacityActualWattHours": 0, "CapacityRatedWattHours": 96,
  }).battery()
  assert_true(pack.manufacturer() is Value(" Demo Battery Works "))
  assert_true(pack.model() is Value("CellPack-02"))
  assert_true(pack.part_number() is Value("0007-PN"))
  assert_true(pack.spare_part_number() is Value("0009-SP"))
  assert_true(pack.serial_number() is Value("000012-SYN"))
  assert_true(pack.capacity_actual_watt_hours is Value(0.0) && pack.capacity_rated_watt_hours is Value(96.0))

  let other = parse_resource(uri + "/B", {
    "Manufacturer": null, "Model": "", "PartNumber": "0004",
    "Assembly": { "@odata.id": "/redfish/v1/Chassis/demo/Assembly" },
  }).battery()
  assert_true(other.manufacturer() is Null && other.model() is Value(""))
  assert_true(other.part_number() is Value("0004") && other.spare_part_number() is Missing)
  assert_true(other.serial_number() is Missing)
  let empty = parse_resource(uri + "/C", {
    "SparePartNumber": "", "SerialNumber": null,
  }).battery()
  assert_true(empty.manufacturer() is Missing && empty.model() is Missing)
  assert_true(empty.part_number() is Missing && empty.spare_part_number() is Value(""))
  assert_true(empty.serial_number() is Null)
}

///|
test "battery dates and versions retain their individual saved text" {
  let uri = "/redfish/v1/Chassis/demo/PowerSubsystem/Batteries/A"
  let pack = parse_resource(uri, {
    "ProductionDate": "2025-01-16T09:08:07.1200+05:30",
    "ServicedDate": "2025-02-21T18:15:00.000-03:30",
    "Version": "002-HW.B", "FirmwareVersion": "0007-FW.rc1",
  }).battery()
  assert_true(pack.production_date() is Value("2025-01-16T09:08:07.1200+05:30"))
  assert_true(pack.serviced_date() is Value("2025-02-21T18:15:00.000-03:30"))
  assert_true(pack.hardware_version() is Value("002-HW.B"))
  assert_true(pack.firmware_version() is Value("0007-FW.rc1"))

  let newly_made = parse_resource(uri, {
    "ProductionDate": "2025-01-16T00:00:00Z", "Version": "",
    "FirmwareVersion": null,
  }).battery()
  assert_true(newly_made.production_date() is Value("2025-01-16T00:00:00Z"))
  assert_true(newly_made.serviced_date() is Missing)
  assert_true(newly_made.hardware_version() is Value("") && newly_made.firmware_version() is Null)

  let in_service = parse_resource(uri, {
    "ProductionDate": null, "ServicedDate": "2025-02-21T18:15:00.000-03:30",
    "FirmwareVersion": "0001",
  }).battery()
  assert_true(in_service.production_date() is Null && in_service.serviced_date() is Value("2025-02-21T18:15:00.000-03:30"))
  assert_true(in_service.hardware_version() is Missing && in_service.firmware_version() is Value("0001"))
}

///|
test "battery location and service flags use the selected record" {
  let uri = "/redfish/v1/Chassis/demo/PowerSubsystem/Batteries/A"
  let pack = parse_resource(uri, {
    "Location": {
      "PartLocation": { "ServiceLabel": "DEMO-BAT-00", "LocationOrdinalValue": 0 },
      "PartLocationContext": "Battery tray",
      "Placement": { "RackOffset": 0, "RackOffsetUnits": "EIA_310" },
    },
    "LocationIndicatorActive": false, "HotPluggable": false, "Replaceable": true,
  }).battery()
  guard pack.location() is Value(loc) else { fail("expected a saved battery location") }
  assert_true(loc.component.service_label is Value("DEMO-BAT-00"))
  assert_true(loc.component.part_location_context is Value("Battery tray"))
  assert_true(loc.location_ordinal_value is Value(0L) && loc.rack_offset is Value(0L))
  assert_true(loc.rack_offset_units is Value("EIA_310"))
  assert_true(pack.location_indicator_active() is Value(false))
  assert_true(pack.hot_pluggable() is Value(false) && pack.replaceable() is Value(true))

  let partial = parse_resource(uri, {
    "Location": { "PartLocation": { "ServiceLabel": "" }, "Placement": null },
    "LocationIndicatorActive": true, "Replaceable": null,
  }).battery()
  guard partial.location() is Value(pos) else { fail("expected a partial location") }
  assert_true(pos.component.service_label is Value("") && pos.location_ordinal_value is Missing)
  assert_true(pos.rack_offset is Null && pos.rack_offset_units is Null)
  assert_true(partial.location_indicator_active() is Value(true))
  assert_true(partial.hot_pluggable() is Missing && partial.replaceable() is Null)

  let unknown = parse_resource(uri, {
    "Location": null, "LocationIndicatorActive": null, "HotPluggable": true, "Replaceable": false,
  }).battery()
  assert_true(unknown.location() is Null && unknown.location_indicator_active() is Null)
  assert_true(unknown.hot_pluggable() is Value(true) && unknown.replaceable() is Value(false))
  let absent = parse_resource(uri, { "Assembly": { "@odata.id": "/redfish/v1/Chassis/demo/Assembly" } }).battery()
  assert_true(absent.location() is Missing && absent.location_indicator_active() is Missing)
  assert_true(absent.hot_pluggable() is Missing && absent.replaceable() is Missing)
}
