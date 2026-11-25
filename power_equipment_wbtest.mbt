///|
async test "power equipment summary lists six independent declarations without reading them" {
  let root = "/redfish/v1/"
  let equipment = root + "PowerEquipment/site"
  let bus = equipment + "/Buses"
  let floor = equipment + "/Floor"
  let shelves = equipment + "/Shelves"
  let rack = equipment + "/Rack"
  let switches = equipment + "/Switches"
  let transfer = equipment + "/Transfer"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (root, { "PowerEquipment": link(equipment) }),
      (
        equipment,
        {
          "Id": "site",
          "Status": { "Health": "OK", "HealthRollup": "Warning" },
          "ElectricalBuses": link(bus),
          "FloorPDUs": link(floor),
          "PowerShelves": link(shelves),
          "RackPDUs": link(rack),
          "Switchgear": link(switches),
          "TransferSwitches": link(transfer),
          "Links": { "ManagedBy": [link("/redfish/v1/Managers/demo")] },
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  guard client.power_equipment(client.service_root()) is Value(summary) &&
    summary.status is Value(health) else {
    fail("expected only the advertised power equipment")
  }
  assert_eq(summary.resource.uri, equipment)
  assert_eq(health.health.value(), Some("OK"))
  assert_eq(health.health_rollup.value(), Some("Warning"))
  assert_eq(
    [
      summary.electrical_buses_uri.value(),
      summary.floor_pdus_uri.value(),
      summary.power_shelves_uri.value(),
      summary.rack_pdus_uri.value(),
      summary.switchgear_uri.value(),
      summary.transfer_switches_uri.value(),
    ],
    [
      Some(bus),
      Some(floor),
      Some(shelves),
      Some(rack),
      Some(switches),
      Some(transfer),
    ],
  )
  assert_eq(reads, [root, equipment])
  assert_eq(client.get_power_equipment(equipment).resource.uri, equipment)
  assert_eq(reads, [root, equipment, equipment])
}

///|
async test "power equipment summary retains omitted and null categories without defaults" {
  let root = "/redfish/v1/"
  let equipment = root + "PowerEquipment/site"
  let snapshot = Client::from_inventory(
    Map([(equipment, { "Id": "site", "Status": { "Health": "Warning" } })]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(client.power_equipment(parse_resource(root, {})) is Missing)
  assert_true(
    client.power_equipment(parse_resource(root, { "PowerEquipment": null }))
    is Null,
  )
  let embedded = parse_resource(root, {
    "PowerEquipment": {
      "@odata.id": Json::string(equipment),
      "Id": "site",
      "RackPDUs": null,
    },
  })
  guard client.power_equipment(embedded) is Value(inline) else {
    fail("expected the local summary")
  }
  assert_true(
    inline.rack_pdus_uri is Null &&
    inline.floor_pdus_uri is Missing &&
    inline.status is Missing,
  )
  assert_eq(reads, [])
  guard client.power_equipment(embedded) is Value(fresh) &&
    fresh.status is Value(health) else {
    fail("expected the advertised summary on explicit refresh")
  }
  assert_eq(health.health.value(), Some("Warning"))
  assert_eq(reads, [equipment])
}

///|
test "invalid category URI shape does not invent a distribution endpoint" {
  let path = "/redfish/v1/PowerEquipment/site"
  for
    payload in [
      ({ "RackPDUs": "/redfish/v1/PowerEquipment/site/Rack" } : Json),
      { "FloorPDUs": {} },
    ] {
    try parse_resource(path, payload).power_equipment() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected invalid equipment collection link")
    }
  }
}
