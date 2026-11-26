///|
async test "chassis and adapters read only their own reported service locations" {
  let rack = "/redfish/v1/Chassis/rack"
  let collection = rack + "/NetworkAdapters"
  let adapter = collection + "/A"
  let spare = collection + "/B"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let controller : Json = {
    "Location": {
      "PartLocation": { "ServiceLabel": "Controller 1" },
      "PartLocationContext": "Adapter board",
    },
  }
  for labelled_chassis in [true, false] {
    let owner : Json = if labelled_chassis {
      {
        "NetworkAdapters": link(collection),
        "Location": {
          "PartLocation": { "ServiceLabel": "RACK-4" },
          "PartLocationContext": "Room 4",
        },
      }
    } else {
      { "NetworkAdapters": link(collection) }
    }
    let client = @moonredfish.Client::from_inventory(
      Map([
        (rack, owner),
        (collection, { "Members": [link(adapter), link(spare)] }),
        (
          adapter,
          {
            "Id": "A",
            "Location": {
              "PartLocation": { "ServiceLabel": " NIC A " },
              "PartLocationContext": "Rear riser",
            },
            "Controllers": [controller],
          },
        ),
        (spare, { "Id": "B", "Controllers": [controller] }),
      ]),
    )
    let chassis = client.get(rack).chassis_info()
    let adapters = chassis.network_adapters(client)
    guard adapters.items is Value([a, b]) && adapters.failures.is_empty() else {
      fail("expected two saved adapters")
    }
    if labelled_chassis {
      guard chassis.location() is Value(location) else {
        fail("expected the chassis location")
      }
      assert_true(
        location.service_label is Value("RACK-4") &&
        location.part_location_context is Value("Room 4"),
      )
    } else {
      assert_true(chassis.location() is Missing)
    }
    guard a.location() is Value(location) else {
      fail("expected adapter A's location")
    }
    assert_true(
      location.service_label is Value(" NIC A ") &&
      location.part_location_context is Value("Rear riser"),
    )
    assert_true(b.location() is Missing)
  }
}

///|
test "chassis and adapter preserve null and empty location declarations" {
  let rack = "/redfish/v1/Chassis/rack"
  let adapter = rack + "/NetworkAdapters/A"
  for
    location in [
      Json::null(),
      {},
      { "PartLocation": { "ServiceLabel": "" }, "PartLocationContext": null },
    ] {
    let body : Json = { "Location": location }
    let chassis_value = @moonredfish.parse_resource(rack, body)
      .chassis_info()
      .location()
    let adapter_value = @moonredfish.parse_resource(adapter, body)
      .network_adapter()
      .location()
    for value in [chassis_value, adapter_value] {
      match location {
        Null => assert_true(value is Null)
        { "PartLocation": _, .. } => {
          guard value is Value(part) else {
            fail("expected the declared part location")
          }
          assert_true(
            part.service_label is Value("") &&
            part.part_location_context is Null,
          )
        }
        _ => {
          guard value is Value(part) else {
            fail("expected an empty location object")
          }
          assert_true(
            part.service_label is Missing &&
            part.part_location_context is Missing,
          )
        }
      }
    }
  }
}

///|
test "chassis mechanical specifications preserve independent values and units" {
  let uri = "/redfish/v1/Chassis/sled-demo"
  let physical = @moonredfish.parse_resource(uri, {
    "ChassisType": "RackMount",
    "HeightMm": 65.75, "WidthMm": 438.25, "DepthMm": 610.5, "WeightKg": 17.125,
    "RackMountDepthMm": 750,
  }).chassis_info().dimensions()
  assert_true(physical.height_mm is Value(65.75))
  assert_true(physical.width_mm is Value(438.25))
  assert_true(physical.depth_mm is Value(610.5))
  assert_true(physical.weight_kg is Value(17.125))
  assert_true(physical.height_rack_units is Missing)

  let rack_height = @moonredfish.parse_resource(uri, {
    "HeightRackUnits": 1.5, "WeightKg": null, "WidthMm": 0,
  }).chassis_info().dimensions()
  assert_true(rack_height.height_rack_units is Value(1.5))
  assert_true(rack_height.height_mm is Missing && rack_height.depth_mm is Missing)
  assert_true(rack_height.width_mm is Value(0.0) && rack_height.weight_kg is Null)
}

///|
test "rack mounting space and equipment dimensions are independently reported" {
  let uri = "/redfish/v1/Chassis/rack"
  let rack = @moonredfish.parse_resource(uri, {
    "ChassisType": "Rack", "DepthMm": 1100, "WidthMm": 740,
    "RackMountCapacityUnits": 42.5, "RackMountDepthMm": 884.5,
    "RackMountWidth": "EIA_310_Telco", "RackUnits": "EIA_310",
  }).chassis_info()
  let mount = rack.rack_mount()
  assert_true(mount.capacity_units is Value(42.5) && mount.depth_mm is Value(884.5))
  assert_true(mount.width_type is Value("EIA_310_Telco") && mount.rack_units is Value("EIA_310"))
  assert_true(rack.dimensions().depth_mm is Value(1100.0))
  assert_true(rack.dimensions().height_rack_units is Missing)

  let partial = @moonredfish.parse_resource(uri, {
    "ChassisType": "Rack", "DepthMm": 1100,
    "RackMountCapacityUnits": 0, "RackMountDepthMm": null,
    "RackMountWidth": "FutureWidth", "RackUnits": "FutureUnits",
  }).chassis_info().rack_mount()
  assert_true(partial.capacity_units is Value(0.0) && partial.depth_mm is Null)
  assert_true(partial.width_type is Value("FutureWidth") && partial.rack_units is Value("FutureUnits"))

  let sled = @moonredfish.parse_resource("/redfish/v1/Chassis/sled-demo", {
    "ChassisType": "RackMount", "HeightRackUnits": 1.5, "DepthMm": 610.5,
    "RackUnits": "OpenU",
  }).chassis_info().rack_mount()
  assert_true(sled.capacity_units is Missing && sled.depth_mm is Missing)
  assert_true(sled.width_type is Missing && sled.rack_units is Value("OpenU"))
}

///|
test "chassis part identifiers and hardware revision preserve reported text" {
  let uri = "/redfish/v1/Chassis/sled-demo"
  let chassis = @moonredfish.parse_resource(uri, {
    "SKU": "0007-SKU", "PartNumber": "0014-PN", "SparePartNumber": "0009-SP",
    "Version": "003-Rev.B",
  }).chassis_info()
  assert_true(chassis.sku() is Value("0007-SKU"))
  assert_true(chassis.part_number is Value("0014-PN"))
  assert_true(chassis.spare_part_number() is Value("0009-SP"))
  assert_true(chassis.hardware_version() is Value("003-Rev.B"))

  let partial = @moonredfish.parse_resource(uri, {
    "PartNumber": "0014-PN", "SKU": "", "SparePartNumber": null,
    "Oem": { "Example": { "FirmwareVersion": "FW-7.4" } },
  }).chassis_info()
  assert_true(partial.sku() is Value(""))
  assert_true(partial.spare_part_number() is Null)
  assert_true(partial.hardware_version() is Missing)
  let other = @moonredfish.parse_resource(uri, {
    "PartNumber": "0014-PN", "Version": null,
  }).chassis_info()
  assert_true(other.sku() is Missing && other.spare_part_number() is Missing)
  assert_true(other.hardware_version() is Null)
}

///|
test "chassis replacement flags and captured readiness are independent" {
  let uri = "/redfish/v1/Chassis/sled-demo"
  let saved = @moonredfish.parse_resource(uri, {
    "Replaceable": true, "HotPluggable": true, "ReadyToRemove": false,
  }).chassis_info()
  assert_true(saved.replaceable() is Value(true))
  assert_true(saved.hot_pluggable() is Value(true))
  assert_true(saved.ready_to_remove() is Value(false))

  let partial = @moonredfish.parse_resource(uri, {
    "Replaceable": false, "HotPluggable": null, "ReadyToRemove": true,
  }).chassis_info()
  assert_true(partial.replaceable() is Value(false))
  assert_true(partial.hot_pluggable() is Null)
  assert_true(partial.ready_to_remove() is Value(true))

  let cold = @moonredfish.parse_resource(uri, {
    "Replaceable": null, "HotPluggable": false, "ReadyToRemove": null,
  }).chassis_info()
  assert_true(cold.replaceable() is Null)
  assert_true(cold.hot_pluggable() is Value(false))
  assert_true(cold.ready_to_remove() is Null)

  let missing = @moonredfish.parse_resource(uri, {
    "PowerState": "Off", "Status": { "Health": "OK" },
    "Links": { "ContainedBy": { "@odata.id": "/redfish/v1/Chassis/rack" } },
  }).chassis_info()
  assert_true(missing.replaceable() is Missing)
  assert_true(missing.hot_pluggable() is Missing)
  assert_true(missing.ready_to_remove() is Missing)
}

///|
test "saved Supermicro chassis identifiers keep their namespace and wire text" {
  let uri = "/redfish/v1/Chassis/demo"
  let chassis = @moonredfish.parse_resource(uri, {
    "SerialNumber": "DEMO-enclosure", "UUID": "standard-uuid",
    "BoardID": "top-level", "GUID": "top-level-guid",
    "Oem": {
      "Other": { "BoardSerialNumber": "other-serial" },
      "Supermicro": {
        "BoardID": "0x00bA", "BoardSerialNumber": "0007-DEMO",
        "GUID": "00000000-0000-4000-8000-00000000aBcD",
      },
    },
  }).chassis_info()
  guard chassis.supermicro_identifiers() is Value(ids) else { fail("expected Supermicro") }
  assert_true(ids.board_id is Value("0x00bA"))
  assert_true(ids.board_serial_number is Value("0007-DEMO"))
  assert_true(ids.guid is Value("00000000-0000-4000-8000-00000000aBcD"))
  assert_true(chassis.serial_number is Value("DEMO-enclosure") && chassis.uuid is Value("standard-uuid"))

  let partial = @moonredfish.parse_resource(uri, {
    "SerialNumber": "DEMO-enclosure", "UUID": "standard-uuid",
    "Oem": { "Supermicro": { "BoardID": "", "GUID": null } },
  }).chassis_info().supermicro_identifiers()
  guard partial is Value(p) else { fail("expected a partial report") }
  assert_true(p.board_id is Value("") && p.board_serial_number is Missing && p.guid is Null)
  let unrelated = @moonredfish.parse_resource(uri, {
    "BoardID": "unqualified", "Manufacturer": "Supermicro",
    "Oem": { "Other": { "GUID": "other", "BoardSerialNumber": "other-serial" } },
  }).chassis_info()
  assert_true(unrelated.supermicro_identifiers() is Missing)
  assert_true(@moonredfish.parse_resource(uri, {
    "Oem": { "Supermicro": null },
  }).chassis_info().supermicro_identifiers() is Null)
}

///|
test "chassis equipment names retain ordered labels and independent presence" {
  let uri = "/redfish/v1/Chassis/sled-demo"
  let saved = @moonredfish.parse_resource(uri, {
    "ElectricalSourceNames": ["Feed B", null, "", "Feed B", "Feed A"],
    "HeatingCoolingEquipmentNames": ["CDU 02", " Room A ", "CDU 02", null, ""],
  }).chassis_info()
  assert_true(saved.electrical_source_names() is Value([
    Value("Feed B"), Null, Value(""), Value("Feed B"), Value("Feed A"),
  ]))
  assert_true(saved.heating_cooling_equipment_names() is Value([
    Value("CDU 02"), Value(" Room A "), Value("CDU 02"), Null, Value(""),
  ]))

  let partial = @moonredfish.parse_resource(uri, {
    "ElectricalSourceNames": null, "HeatingCoolingEquipmentNames": [],
  }).chassis_info()
  assert_true(partial.electrical_source_names() is Null)
  assert_true(partial.heating_cooling_equipment_names() is Value([]))
  let reverse = @moonredfish.parse_resource(uri, {
    "ElectricalSourceNames": [], "HeatingCoolingEquipmentNames": null,
  }).chassis_info()
  assert_true(reverse.electrical_source_names() is Value([]))
  assert_true(reverse.heating_cooling_equipment_names() is Null)
  let missing = @moonredfish.parse_resource(uri, {
    "ElectricalSourceManagerURIs": ["/demo/power"], "HeatingCoolingManagerURIs": ["/demo/thermal"],
  }).chassis_info()
  assert_true(missing.electrical_source_names() is Missing)
  assert_true(missing.heating_cooling_equipment_names() is Missing)
}

///|
test "chassis locator reports keep the modern flag and legacy enum independent" {
  let uri = "/redfish/v1/Chassis/sled-demo"
  let mixed = @moonredfish.parse_resource(uri, {
    "LocationIndicatorActive": false, "IndicatorLED": "Blinking",
  }).chassis_info()
  assert_true(mixed.location_indicator_active() is Value(false) && mixed.indicator_led() is Value("Blinking"))
  let legacy = @moonredfish.parse_resource(uri, { "IndicatorLED": "FutureMode" }).chassis_info()
  assert_true(legacy.location_indicator_active() is Missing && legacy.indicator_led() is Value("FutureMode"))
  let modern = @moonredfish.parse_resource(uri, { "LocationIndicatorActive": true }).chassis_info()
  assert_true(modern.location_indicator_active() is Value(true) && modern.indicator_led() is Missing)
  let unset = @moonredfish.parse_resource(uri, { "LocationIndicatorActive": null, "IndicatorLED": null }).chassis_info()
  assert_true(unset.location_indicator_active() is Null && unset.indicator_led() is Null)
}
