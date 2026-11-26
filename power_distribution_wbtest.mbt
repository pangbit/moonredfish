///|
async test "rack and floor PDUs read only their separate declared collections and exact ratings" {
  let root = "/redfish/v1/"
  let equipment = root + "PowerEquipment/site"
  let racks = equipment + "/Rack"
  let floor = equipment + "/Floor"
  let next = racks + "?$skiptoken=second"
  let first = racks + "/B"
  let missing = racks + "/unavailable"
  let last = racks + "/A"
  let other = floor + "/B"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let wire = @json.parse(
    (
      #|{"Id":"B","EquipmentType":"RackPDU","PowerCapacityVA":9007199254740993,
      #| "Manufacturer":"Demo Power","Model":"Rack-6","PartNumber":"DEMO-PDU","SerialNumber":"DEMO-RACK-B","FirmwareVersion":"1.1",
      #| "Status":{"Health":"Warning"},"Metrics":{"@odata.id":"/redfish/v1/PowerEquipment/ignored-metrics"},
      #| "Outlets":{"@odata.id":"/redfish/v1/PowerEquipment/ignored-outlets"},
      #| "Branches":{"@odata.id":"/redfish/v1/PowerEquipment/ignored-circuits"},
      #| "Actions":{"#PowerDistribution.TransferControl":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (root, { "PowerEquipment": link(equipment) }),
      (
        equipment,
        {
          "RackPDUs": link(racks),
          "FloorPDUs": link(floor),
          "PowerShelves": link(equipment + "/Shelves"),
        },
      ),
      (
        racks,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (first, wire),
      (last, { "Id": "A", "PowerCapacityVA": null }),
      (floor, { "Members": [link(other)] }),
      (other, { "Id": "B", "EquipmentType": "FloorPDU", "PowerCapacityVA": 0 }),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    default_query_options: [with_collection_query_opts([with_expand("*")])],
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  guard client.power_equipment(client.service_root()) is Value(owner) else {
    fail("expected the advertised power equipment")
  }
  let rack_unit = owner.rack_pdus(client)
  guard rack_unit.items is Value([b, a]) && b.status is Value(health) else {
    fail("expected the two readable rack PDUs across pages")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(b.equipment_type.value(), Some("RackPDU"))
  assert_eq(b.manufacturer.value(), Some("Demo Power"))
  assert_eq(b.model.value(), Some("Rack-6"))
  assert_eq(b.part_number.value(), Some("DEMO-PDU"))
  assert_eq(b.serial_number.value(), Some("DEMO-RACK-B"))
  assert_eq(b.firmware_version.value(), Some("1.1"))
  assert_eq(b.power_capacity_va.value(), Some(9007199254740993UL))
  assert_eq(health.health.value(), Some("Warning"))
  assert_true(a.power_capacity_va is Null && a.equipment_type is Missing)
  assert_eq(rack_unit.failures.length(), 1)
  assert_true(rack_unit.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [root, equipment, racks, next, first, missing, last])
  guard owner.floor_pdus(client).items is Value([floor_unit]) else {
    fail("expected the independent floor PDU")
  }
  assert_eq(floor_unit.resource.uri, other)
  assert_eq(floor_unit.resource.id, b.resource.id)
  assert_eq(floor_unit.equipment_type.value(), Some("FloorPDU"))
  assert_eq(floor_unit.power_capacity_va.value(), Some(0UL))
  assert_eq(reads, [
    root, equipment, racks, next, first, missing, last, floor, other,
  ])
  assert_eq(client.get_power_distribution(other).resource.uri, other)
}

///|
async test "no PDU requests are made when the two collection declarations are absent or null" {
  let path = "/redfish/v1/PowerEquipment/site"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let equipment = parse_resource(path, { "RackPDUs": null }).power_equipment()
  for collection in [equipment.rack_pdus(client), equipment.floor_pdus(client)] {
    assert_true(collection.items is Null && collection.failures.is_empty())
  }
  assert_eq(reads, [])
}

///|
test "distribution unit asset and location retain independent availability" {
  let uri = "/redfish/v1/PowerEquipment/RackPDUs/R1"
  let absent = parse_resource(uri, {}).power_distribution()
  assert_true(absent.asset_tag() is Missing && absent.location() is Missing)
  let nulls = parse_resource(uri, { "AssetTag": null, "Location": null }).power_distribution()
  assert_true(nulls.asset_tag() is Null && nulls.location() is Null)
  let unit = parse_resource(uri, {
    "AssetTag": "",
    "Location": {
      "PartLocation": { "LocationOrdinalValue": 0 },
      "PartLocationContext": null,
      "Placement": { "RackOffset": null, "RackOffsetUnits": "OpenU" },
    },
  }).power_distribution()
  assert_true(unit.asset_tag() is Value(""))
  guard unit.location() is Value(loc) else { fail("expected saved location") }
  assert_true(loc.component.service_label is Missing && loc.component.part_location_context is Null)
  assert_true(loc.location_ordinal_value is Value(0L) && loc.rack_offset is Null)
  assert_true(loc.rack_offset_units is Value("OpenU"))
  let partial = parse_resource(uri, {
    "Location": { "PartLocation": null, "Placement": { "RackOffset": 0 } },
  }).power_distribution()
  guard partial.location() is Value(loc) else { fail("expected partial location") }
  assert_true(loc.component.service_label is Null && loc.location_ordinal_value is Null)
  assert_true(loc.rack_offset is Value(0L) && loc.rack_offset_units is Missing)
}

///|
test "distribution unit label and UUID preserve the selected fields" {
  let uri = "/redfish/v1/PowerEquipment/RackPDUs/R1"
  let unit = parse_resource(uri, {
    "UserLabel": " Demo feed A ", "UUID": "00000000-0000-4000-8000-000000000aA1",
  }).power_distribution()
  assert_true(unit.user_label() is Value(" Demo feed A "))
  assert_true(unit.uuid() is Value("00000000-0000-4000-8000-000000000aA1"))
  let unassigned = parse_resource(uri, {
    "UserLabel": "", "UUID": null,
  }).power_distribution()
  assert_true(unassigned.user_label() is Value("") && unassigned.uuid() is Null)
  let partial = parse_resource(uri, { "UserLabel": null, "UUID": "" }).power_distribution()
  assert_true(partial.user_label() is Null && partial.uuid() is Value(""))
  let absent = parse_resource(uri, {
    "Id": "R1", "Name": "Rack PDU", "AssetTag": "00042",
  }).power_distribution()
  assert_true(absent.user_label() is Missing && absent.uuid() is Missing)
}

///|
test "distribution unit production date and hardware version retain the reported text" {
  let path = "/redfish/v1/PowerEquipment/RackPDUs/R1"
  let unit = parse_resource(path, {
    "ProductionDate": "2024-06-18T07:08:09.120+05:45",
    "Version": "0007-B",
    "FirmwareVersion": "FW-4.2",
  }).power_distribution()
  assert_true(unit.production_date() is Value("2024-06-18T07:08:09.120+05:45"))
  assert_true(unit.hardware_version() is Value("0007-B"))
  assert_true(unit.firmware_version is Value("FW-4.2"))
  let partial = parse_resource(path, {
    "ProductionDate": null, "FirmwareVersion": "FW-8.0",
  }).power_distribution()
  assert_true(partial.production_date() is Null && partial.hardware_version() is Missing)
  let other = parse_resource(path, { "Version": null }).power_distribution()
  assert_true(other.production_date() is Missing && other.hardware_version() is Null)
  let empty = parse_resource(path, { "Version": "" }).power_distribution()
  assert_true(empty.hardware_version() is Value(""))
}

///|
test "apparent power rating keeps the exact unsigned range and distinguishes null" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/A"
  let max = @json.parse(
    "{\"PowerCapacityVA\":18446744073709551615}",
    preserve_number_repr=true,
  )
  assert_eq(
    parse_resource(path, max).power_distribution().power_capacity_va.value(),
    Some(18446744073709551615UL),
  )
  assert_true(
    parse_resource(path, {}).power_distribution().power_capacity_va is Missing,
  )
  assert_true(
    parse_resource(path, { "PowerCapacityVA": null }).power_distribution().power_capacity_va
    is Null,
  )
  for
    body in [
      ({ "PowerCapacityVA": -1 } : Json),
      { "PowerCapacityVA": 1.5 },
      { "PowerCapacityVA": "6000" },
    ] {
    try parse_resource(path, body).power_distribution() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected an invalid apparent power rating")
    }
  }
}
