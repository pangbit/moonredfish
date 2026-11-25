///|
async test "cooling filter inventory keeps service and rated hours separate across pages" {
  let rack = "/redfish/v1/Chassis/rack"
  let thermal = rack + "/ThermalSubsystem"
  let filters = thermal + "/LiquidFilters/current"
  let page2 = filters + "?$skiptoken=opaque-2"
  let first = filters + "/B"
  let missing = filters + "/unavailable"
  let last = filters + "/A"
  let pressure_sensor = rack + "/Sensors/filter-pressure"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "ThermalSubsystem": link(thermal) }),
      (thermal, { "Filters": link(filters) }),
      (
        filters,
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
          "Manufacturer": "Demo vendor",
          "Model": "Demo coolant filter",
          "PartNumber": "DEMO-FILT-B",
          "SparePartNumber": "DEMO-FILT-SP",
          "SerialNumber": "SYNTHETIC-FILTER-B",
          "PhysicalContext": "Filter",
          "ServiceHours": 1200.5,
          "RatedServiceHours": 5000,
          "ServicedDate": "2025-01-01T00:00:00Z",
          "DeltaLiquidPressurekPa": {
            "Reading": 1.45,
            "DataSourceUri": Json::string(pressure_sensor),
          },
          "Replaceable": true,
          "HotPluggable": false,
          "Status": { "Health": "OK" },
        },
      ),
      (
        last,
        {
          "Id": "A",
          "ServiceHours": 0,
          "RatedServiceHours": null,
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
    fail("expected advertised subsystem")
  }
  let inventory = client.list_filters(subsystem)
  guard inventory.items is Value([b, a]) &&
    b.delta_liquid_pressure_kpa is Value(pressure) else {
    fail("expected ordered readable filters and pressure")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(b.service_hours.value(), Some(1200.5))
  assert_eq(b.rated_service_hours.value(), Some(5000.0))
  assert_eq(a.service_hours.value(), Some(0.0))
  assert_true(
    a.rated_service_hours is Null && a.delta_liquid_pressure_kpa is Missing,
  )
  for
    pair in [
      (b.manufacturer, "Demo vendor"),
      (b.model, "Demo coolant filter"),
      (b.part_number, "DEMO-FILT-B"),
      (b.spare_part_number, "DEMO-FILT-SP"),
      (b.serial_number, "SYNTHETIC-FILTER-B"),
      (b.physical_context, "Filter"),
      (b.serviced_date, "2025-01-01T00:00:00Z"),
    ] {
    let (field, expected) = pair
    assert_eq(field.value(), Some(expected))
  }
  assert_eq(b.replaceable.value(), Some(true))
  assert_eq(b.hot_pluggable.value(), Some(false))
  assert_eq(pressure.reading.value(), Some(1.45))
  assert_eq(pressure.data_source_uri().value(), Some(pressure_sensor))
  guard a.status is Value(health) else { fail("expected filter health") }
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, thermal, filters, page2, first, missing, last])
  assert_eq(client.get_filter(last).resource.uri, last)
  try client.filters(subsystem) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict collection failure")
  }
}

///|
async test "filter links preserve missing, null, and valid empty declarations" {
  let thermal = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let filters = thermal + "/Filters"
  let client = Client::from_inventory(Map([(filters, { "Members": [] })]))
  let missing = parse_resource(thermal, {})
  let not_reported = parse_resource(thermal, { "Filters": null })
  let empty = parse_resource(thermal, {
    "Filters": { "@odata.id": Json::string(filters) },
  })
  assert_true(client.filters(missing) is Missing)
  assert_true(client.filters(not_reported) is Null)
  for owner in [missing, not_reported, empty] {
    let result = client.list_filters(owner)
    assert_true(result.items is Null && result.failures.is_empty())
  }
  assert_true(client.filters(empty) is Value([]))
}

///|
test "filters reject non-numeric service hours and preserve null excerpt readings" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Filters/A"
  let filter = parse_resource(uri, {
    "ServiceHours": null,
    "DeltaLiquidPressurekPa": { "Reading": null },
  }).filter()
  guard filter.delta_liquid_pressure_kpa is Value(pressure) else {
    fail("expected explicitly reported excerpt")
  }
  assert_true(pressure.reading is Null && filter.service_hours is Null)
  try parse_resource(uri, { "RatedServiceHours": "5000" }).filter() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected service hours wrong type")
  }
}
