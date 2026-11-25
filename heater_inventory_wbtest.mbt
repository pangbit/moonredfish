///|
async test "heater inventory retains readable hardware and no heater telemetry or related component reads" {
  let rack = "/redfish/v1/Chassis/rack"
  let thermal = rack + "/ThermalSubsystem"
  let heaters = thermal + "/LocalHeaters/current"
  let page2 = heaters + "?$skiptoken=next"
  let first = heaters + "/B"
  let missing = heaters + "/unavailable"
  let last = heaters + "/A"
  let cpu = "/redfish/v1/Systems/node/Processors/cpu0"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "ThermalSubsystem": link(thermal) }),
      (thermal, { "Heaters": link(heaters) }),
      (
        heaters,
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
          "Model": "Demo CPU heater",
          "PartNumber": "DEMO-HEATER-B",
          "SparePartNumber": "DEMO-HEATER-SP",
          "SerialNumber": "SYNTHETIC-HEATER-B",
          "PhysicalContext": "CPU",
          "HotPluggable": false,
          "Status": { "State": "Enabled", "Health": "OK" },
          "Links": { "Processors": [link(cpu)] },
          "Metrics": link(first + "/Metrics"),
          "Assembly": link(first + "/Assembly"),
        },
      ),
      (
        last,
        {
          "Id": "A",
          "Model": "Demo board heater",
          "HotPluggable": null,
          "PhysicalContext": "SystemBoard",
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
    fail("expected advertised thermal subsystem")
  }
  let inventory = client.list_heaters(owner)
  guard inventory.items is Value([b, a]) &&
    b.status is Value(first_status) &&
    a.status is Value(last_status) else {
    fail("expected two heaters in service order")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  for
    pair in [
      (b.manufacturer, "Demo vendor"),
      (b.model, "Demo CPU heater"),
      (b.part_number, "DEMO-HEATER-B"),
      (b.spare_part_number, "DEMO-HEATER-SP"),
      (b.serial_number, "SYNTHETIC-HEATER-B"),
      (b.physical_context, "CPU"),
      (a.model, "Demo board heater"),
      (a.physical_context, "SystemBoard"),
      (first_status.state, "Enabled"),
      (first_status.health, "OK"),
      (last_status.health, "Warning"),
    ] {
    let (field, expected) = pair
    assert_eq(field.value(), Some(expected))
  }
  assert_true(b.hot_pluggable is Value(false))
  assert_true(a.hot_pluggable is Null && a.serial_number is Missing)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, thermal, heaters, page2, first, missing, last])
  assert_eq(client.get_heater(last).resource.uri, last)
  try client.heaters(owner) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict heater inventory to fail")
  }
}

///|
async test "heater collection preserves absence, null, and advertised empty pages" {
  let thermal = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let heaters = thermal + "/Heaters"
  let client = Client::from_inventory(Map([(heaters, { "Members": [] })]))
  let missing = parse_resource(thermal, {})
  let null_link = parse_resource(thermal, { "Heaters": null })
  let empty = parse_resource(thermal, {
    "Heaters": { "@odata.id": Json::string(heaters) },
  })
  assert_true(client.heaters(missing) is Missing)
  assert_true(client.heaters(null_link) is Null)
  assert_true(client.heaters(empty) is Value([]))
  for item in [missing, null_link, empty] {
    let result = client.list_heaters(item)
    assert_true(result.items is Null && result.failures.is_empty())
  }
}

///|
test "heater inventory does not coerce invalid physical and hot-plug properties" {
  let uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Heaters/B"
  assert_true(parse_resource(uri, {}).heater().hot_pluggable is Missing)
  for
    json in [
      ({ "HotPluggable": 0 } : Json),
      { "PhysicalContext": { "Name": "CPU" } },
    ] {
    try parse_resource(uri, json).heater() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected an invalid reported heater field to fail")
    }
  }
}
