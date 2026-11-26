///|
test "cooling loop label and location indicator preserve independent field states" {
  let path = "/redfish/v1/ThermalEquipment/CoolingLoops/L1"
  let unassigned = parse_resource(path, {
    "Name": "Demo primary loop", "UserLabel": "", "LocationIndicatorActive": false,
  }).cooling_loop()
  assert_eq(unassigned.resource.name, Some("Demo primary loop"))
  assert_true(unassigned.user_label() is Value(""))
  assert_true(unassigned.location_indicator_active() is Value(false))

  let absent = parse_resource(path, { "Name": "Demo primary loop" }).cooling_loop()
  assert_true(absent.user_label() is Missing && absent.location_indicator_active() is Missing)
  let unset = parse_resource(path, { "UserLabel": null, "LocationIndicatorActive": null }).cooling_loop()
  assert_true(unset.user_label() is Null && unset.location_indicator_active() is Null)
  let active = parse_resource(path, { "UserLabel": null, "LocationIndicatorActive": true }).cooling_loop()
  assert_true(active.user_label() is Null && active.location_indicator_active() is Value(true))
}

///|
test "coolant retains missing, null and local reports on all three owners" {
  let bodies : Array[Json] = [
    {
      "Links": {
        "ConnectedCoolingLoop": { "@odata.id": "/redfish/v1/ThermalEquipment/CoolingLoops/L1" },
        "ConnectedCoolingUnit": { "@odata.id": "/redfish/v1/ThermalEquipment/CDUs/U1" },
      },
    },
    { "Coolant": null },
    { "Coolant": {} },
    { "Coolant": { "CoolantType": "Dielectric", "ServiceHours": 2.5 } },
  ]
  let loops = bodies.map(body => {
    parse_resource("/redfish/v1/ThermalEquipment/CoolingLoops/L1", body)
    .cooling_loop()
    .coolant()
  })
  let units = bodies.map(body => {
    parse_resource("/redfish/v1/ThermalEquipment/CDUs/U1", body)
    .cooling_unit()
    .coolant()
  })
  let connectors = bodies.map(body => {
    parse_resource("/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B", body)
    .coolant_connector()
    .coolant()
  })
  for reports in [loops, units, connectors] {
    guard reports is [Missing, Null, Value(c), Value(reported)] else {
      fail("expected missing, null, empty and populated coolant reports")
    }
    assert_true(
      reported.coolant_type is Value("Dielectric") &&
      reported.service_hours is Value(2.5) &&
      reported.density_kg_per_cubic_meter is Missing,
    )
    assert_true(
      c.coolant_type is Missing &&
      c.additive_name is Missing &&
      c.additive_percent is Missing &&
      c.service_hours is Missing &&
      c.rated_service_hours is Missing &&
      c.density_kg_per_cubic_meter is Missing &&
      c.specific_heat_kj_per_kg_k is Missing &&
      c.serviced_date is Missing,
    )
  }
}

///|
test "coolant reads each nested report independently" {
  let body : Json = {
    "Coolant": {
      "CoolantType": "FutureFluid",
      "AdditiveName": "",
      "AdditivePercent": null,
      "ServiceHours": 0,
      "RatedServiceHours": 12.5,
      "DensityKgPerCubicMeter": 0,
      "SpecificHeatkJoulesPerKgK": 4.1875,
      "ServicedDate": "2025-06-18T09:15:30.250+05:30",
    },
  }
  guard parse_resource("/redfish/v1/ThermalEquipment/CoolingLoops/L1", body)
    .cooling_loop()
    .coolant()
    is Value(report) else {
    fail("expected the loop coolant")
  }
  assert_true(
    report.coolant_type is Value("FutureFluid") &&
    report.additive_name is Value(""),
  )
  assert_true(
    report.additive_percent is Null &&
    report.service_hours is Value(0.0) &&
    report.rated_service_hours is Value(12.5),
  )
  assert_true(
    report.density_kg_per_cubic_meter is Value(0.0) &&
    report.specific_heat_kj_per_kg_k is Value(4.1875) &&
    report.serviced_date is Value("2025-06-18T09:15:30.250+05:30"),
  )
}

///|
test "cooling unit retains explicit null coolant properties" {
  let body : Json = {
    "Coolant": {
      "DensityKgPerCubicMeter": null,
      "SpecificHeatkJoulesPerKgK": null,
      "ServicedDate": null,
    },
  }
  guard parse_resource("/redfish/v1/ThermalEquipment/CDUs/U1", body)
    .cooling_unit()
    .coolant()
    is Value(report) else {
    fail("expected the unit coolant")
  }
  assert_true(
    report.density_kg_per_cubic_meter is Null &&
    report.specific_heat_kj_per_kg_k is Null &&
    report.serviced_date is Null,
  )
}

///|
async test "thermal equipment cooling loops retain reported capacity and condition across pages" {
  let root = "/redfish/v1/"
  let equipment = root + "ThermalEquipment/plant"
  let loops = equipment + "/CoolingLoops/current"
  let next = loops + "?$skiptoken=next"
  let first = loops + "/B"
  let missing = loops + "/unavailable"
  let last = loops + "/A"
  let source = equipment + "/Sensors/level"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "ThermalEquipment": link(equipment) }),
      (equipment, { "CoolingLoops": link(loops) }),
      (
        loops,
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
          "Name": "Demo loop B", "UserLabel": "Loop 002", "LocationIndicatorActive": true,
          "CoolingLoopType": "TCS",
          "SupplyEquipmentNames": ["Demo CDU 2", null, "", "Demo CDU 1"],
          "ConsumingEquipmentNames": ["Demo chassis B", "Demo chassis A"],
          "CoolantLevelPercent": {
            "Reading": 89.5,
            "DataSourceUri": Json::string(source),
          },
          "CoolantLevelStatus": "OK",
          "CoolantQuality": "Warning",
          "RatedFlowLitersPerMinute": 12.5,
          "RatedPressurekPa": 100,
          "CoolingManagerURI": "https://cooling-manager.example.invalid",
          "PrimaryCoolantConnectors": link(first + "/PrimaryCoolantConnectors"),
          "Status": { "Health": "OK" },
        },
      ),
      (
        last,
        {
          "Id": "A",
          "CoolingLoopType": "RowTCS",
          "CoolantLevelPercent": null,
          "RatedFlowLitersPerMinute": 0,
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
  guard client.thermal_equipment(client.service_root()) is Value(owner) else {
    fail("expected advertised thermal equipment")
  }
  let inventory = owner.cooling_loops(client)
  guard inventory.items is Value([b, a]) &&
    b.coolant_level_percent is Value(level) &&
    b.status is Value(b_health) &&
    a.status is Value(a_health) else {
    fail("expected reported loops and the outlet reading")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_true(b.user_label() is Value("Loop 002") && b.location_indicator_active() is Value(true))
  assert_true(a.user_label() is Missing && a.location_indicator_active() is Missing)
  assert_eq([b.loop_type.value(), a.loop_type.value()], [
    Some("TCS"),
    Some("RowTCS"),
  ])
  assert_true(
    b.supply_equipment_name_entries() is Value([Value("Demo CDU 2"), Null, Value(""), Value("Demo CDU 1")]) &&
    b.consuming_equipment_name_entries() is Value([Value("Demo chassis B"), Value("Demo chassis A")]),
  )
  assert_eq(b.supply_equipment_names.value(), Some(["Demo CDU 2", "", "", "Demo CDU 1"]))
  assert_eq(b.consuming_equipment_names.value(), Some(["Demo chassis B", "Demo chassis A"]))
  assert_eq(level.reading.value(), Some(89.5))
  assert_eq(level.data_source_uri().value(), Some(source))
  assert_eq(b.coolant_level_status.value(), Some("OK"))
  assert_eq(b.coolant_quality.value(), Some("Warning"))
  assert_eq(b.rated_flow_liters_per_minute.value(), Some(12.5))
  assert_eq(b.rated_pressure_kpa.value(), Some(100.0))
  assert_eq(a.rated_flow_liters_per_minute.value(), Some(0.0))
  assert_true(
    a.coolant_level_percent is Null &&
    a.coolant_quality is Missing &&
    a.rated_pressure_kpa is Missing,
  )
  assert_eq([b_health.health.value(), a_health.health.value()], [
    Some("OK"),
    Some("Warning"),
  ])
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [root, equipment, loops, next, first, missing, last])
  assert_eq(client.get_cooling_loop(last).resource.uri, last)
  try client.cooling_loops(owner.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict discovery to fail on the unavailable loop")
  }
}

///|
async test "cooling loops honor missing, null and valid empty collection links" {
  let equipment = "/redfish/v1/ThermalEquipment/plant"
  let loops = equipment + "/CoolingLoops"
  let client = Client::from_inventory(Map([(loops, { "Members": [] })]))
  let absent = parse_resource(equipment, {})
  let unreported = parse_resource(equipment, { "CoolingLoops": null })
  let empty = parse_resource(equipment, {
    "CoolingLoops": { "@odata.id": Json::string(loops) },
  })
  assert_true(client.cooling_loops(absent) is Missing)
  assert_true(client.cooling_loops(unreported) is Null)
  assert_true(client.cooling_loops(empty) is Value([]))
  for owner in [absent, unreported, empty] {
    let result = owner.thermal_equipment().cooling_loops(client)
    assert_true(result.items is Null && result.failures.is_empty())
  }
}

///|
test "cooling loop keeps array absence separate from a null item" {
  let path = "/redfish/v1/ThermalEquipment/plant/CoolingLoops/B"
  let absent = parse_resource(path, {}).cooling_loop()
  let present = parse_resource(path, {
    "SupplyEquipmentNames": [],
    "ConsumingEquipmentNames": [null],
  }).cooling_loop()
  let unreported = parse_resource(path, { "SupplyEquipmentNames": null }).cooling_loop()
  assert_true(absent.supply_equipment_name_entries() is Missing)
  assert_true(present.supply_equipment_name_entries() is Value([]))
  assert_true(present.consuming_equipment_name_entries() is Value([Null]))
  assert_true(unreported.supply_equipment_name_entries() is Null)
}

///|
test "cooling loop inventory does not coerce bad ratings or equipment names" {
  let path = "/redfish/v1/ThermalEquipment/plant/CoolingLoops/B"
  for
    raw in [
      ({ "ConsumingEquipmentNames": [0] } : Json),
      { "RatedPressurekPa": "100" },
      { "CoolantLevelStatus": { "Health": "OK" } },
    ] {
    try parse_resource(path, raw).cooling_loop() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected invalid reported property to fail")
    }
  }
}
