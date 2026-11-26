///|
async test "cooling equipment reads only its declared unit category, preserving independent ratings" {
  let root = "/redfish/v1/"
  let equipment = root + "ThermalEquipment/plant"
  let cdus = equipment + "/LiquidModules"
  let next = cdus + "?$skiptoken=second"
  let exchangers = equipment + "/AirRejectors"
  let immersion = equipment + "/Tanks"
  let rpus = equipment + "/ReservoirPumps"
  let first = cdus + "/B"
  let missing = cdus + "/unavailable"
  let last = cdus + "/A"
  let exchanger = exchangers + "/B"
  let bath = immersion + "/0"
  let rpu = rpus + "/0"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let cdu = @json.parse(
    (
      #|{"Id":"B","EquipmentType":"CDU","Manufacturer":"Demo Cooling","Model":"CDU-2",
      #|"CoolingCapacityWatts":9007199254740993,"RatedThermalLossToAirWatts":125,
      #|"PartNumber":"DEMO-CDU","SerialNumber":"DEMO-CDU-2","FirmwareVersion":"1.4.0",
      #|"Status":{"Health":"OK"},"Assembly":{"@odata.id":"/redfish/v1/Assembly/ignored"},
      #|"Filters":{"@odata.id":"/redfish/v1/Filters/ignored"},
      #|"EnvironmentMetrics":{"@odata.id":"/redfish/v1/EnvironmentMetrics/ignored"},
      #|"Actions":{"#CoolingUnit.SetMode":{"target":"/redfish/v1/Actions/ignored"}}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (root, { "ThermalEquipment": link(equipment) }),
      (
        equipment,
        {
          "CDUs": link(cdus),
          "HeatExchangers": link(exchangers),
          "ImmersionUnits": link(immersion),
          "RPUs": link(rpus),
        },
      ),
      (
        cdus,
        {
          "Members": [link(first), link(missing)],
          "Members@odata.nextLink": Json::string(next),
        },
      ),
      (next, { "Members": [link(last)] }),
      (exchangers, { "Members": [link(exchanger)] }),
      (immersion, { "Members": [link(bath)] }),
      (rpus, { "Members": [link(rpu)] }),
      (first, cdu),
      (
        last,
        {
          "Id": "A",
          "CoolingCapacityWatts": 0,
          "RatedThermalLossToAirWatts": null,
        },
      ),
      (
        exchanger,
        {
          "Id": "B",
          "EquipmentType": "HeatExchanger",
          "CoolingCapacityWatts": 8000,
        },
      ),
      (bath, { "Id": "0", "EquipmentType": "ImmersionUnit" }),
      (rpu, { "Id": "0", "Status": { "Health": "Warning" } }),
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
    fail("expected declared equipment")
  }
  let inventory = owner.cdus(client)
  guard inventory.items is Value([b, a]) && b.status is Value(health) else {
    fail("expected the two available CDUs with reported status on B")
  }
  assert_eq([b.resource.uri, a.resource.uri], [first, last])
  assert_eq(b.equipment_type.value(), Some("CDU"))
  assert_eq(b.manufacturer.value(), Some("Demo Cooling"))
  assert_eq(b.model.value(), Some("CDU-2"))
  assert_eq(b.part_number.value(), Some("DEMO-CDU"))
  assert_eq(b.serial_number.value(), Some("DEMO-CDU-2"))
  assert_eq(b.firmware_version.value(), Some("1.4.0"))
  assert_eq(b.cooling_capacity_watts.value(), Some(9007199254740993L))
  assert_eq(b.rated_thermal_loss_to_air_watts.value(), Some(125L))
  assert_eq(health.health.value(), Some("OK"))
  assert_eq(a.cooling_capacity_watts.value(), Some(0L))
  assert_true(a.rated_thermal_loss_to_air_watts is Null)
  assert_eq(inventory.failures.length(), 1)
  assert_true(inventory.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [root, equipment, cdus, next, first, missing, last])
  guard owner.heat_exchangers(client).items is Value([hx]) &&
    owner.immersion_units(client).items is Value([tank]) &&
    owner.rpus(client).items is Value([pump]) else {
    fail("expected the other three independent categories")
  }
  assert_eq([hx.resource.uri, tank.resource.uri, pump.resource.uri], [
    exchanger, bath, rpu,
  ])
  assert_eq([hx.equipment_type.value(), tank.equipment_type.value()], [
    Some("HeatExchanger"),
    Some("ImmersionUnit"),
  ])
  assert_true(
    pump.equipment_type is Missing && pump.cooling_capacity_watts is Missing,
  )
  let direct = client.get_cooling_unit(exchanger)
  assert_eq(direct.cooling_capacity_watts.value(), Some(8000L))
  assert_eq(reads, [
    root, equipment, cdus, next, first, missing, last, exchangers, exchanger, immersion,
    bath, rpus, rpu, exchanger,
  ])
}

///|
async test "missing cooling unit categories are not guessed and empty collections stay local" {
  let equipment = "/redfish/v1/ThermalEquipment/plant"
  let rp = equipment + "/ReservoirPumps"
  let snapshot = Client::from_inventory(Map([(rp, { "Members": [] })]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let owner = parse_resource(equipment, {
    "HeatExchangers": null,
    "RPUs": { "@odata.id": Json::string(rp) },
  }).thermal_equipment()
  for
    inventory in [
      owner.cdus(client),
      owner.heat_exchangers(client),
      owner.immersion_units(client),
      owner.rpus(client),
    ] {
    assert_true(inventory.items is Null && inventory.failures.is_empty())
  }
  assert_eq(reads, [rp])
}

///|
test "cooling unit asset tag and service location retain independent field states" {
  let uri = "/redfish/v1/ThermalEquipment/CDUs/U1"
  let linked = parse_resource(uri, {
    "Links": { "Chassis": [{ "@odata.id": "/redfish/v1/Chassis/rack" }] },
  }).cooling_unit()
  assert_true(linked.asset_tag is Missing && linked.location() is Missing)

  let unreported = parse_resource(uri, {
    "AssetTag": "00047",
    "Location": null,
  }).cooling_unit()
  assert_eq(unreported.asset_tag.value(), Some("00047"))
  assert_true(unreported.location() is Null)

  let partial = parse_resource(uri, {
    "AssetTag": null,
    "Location": { "PartLocation": { "ServiceLabel": "CDU-04" } },
  }).cooling_unit()
  assert_true(partial.asset_tag is Null)
  guard partial.location() is Value(location) else {
    fail("expected the unit's own location")
  }
  assert_eq(location.service_label.value(), Some("CDU-04"))
  assert_true(location.part_location_context is Missing)
}

///|
test "cooling unit manufacture fields preserve vendor text and field availability" {
  let uri = "/redfish/v1/ThermalEquipment/CDUs/U1"
  let reported = parse_resource(uri, {
    "ProductionDate": "2024-03-14T06:07:08.1250-03:30",
    "Version": "0004-Rev.B", "FirmwareVersion": "FW-2.8",
    "Name": "Demo cooling unit", "UserLabel": "",
  }).cooling_unit()
  assert_true(reported.production_date() is Value("2024-03-14T06:07:08.1250-03:30"))
  assert_true(reported.hardware_version() is Value("0004-Rev.B") && reported.firmware_version is Value("FW-2.8"))
  assert_true(reported.user_label() is Value(""))

  let omitted = parse_resource(uri, { "Name": "Demo cooling unit", "FirmwareVersion": "FW-2.8" }).cooling_unit()
  assert_true(omitted.production_date() is Missing && omitted.hardware_version() is Missing && omitted.user_label() is Missing)
  let unavailable = parse_resource(uri, {
    "ProductionDate": null, "Version": null, "FirmwareVersion": "FW-2.8", "UserLabel": null,
  }).cooling_unit()
  assert_true(unavailable.production_date() is Null && unavailable.hardware_version() is Null && unavailable.user_label() is Null)
}

///|
test "cooling unit ratings reject fractions and preserve null or zero" {
  let path = "/redfish/v1/ThermalEquipment/plant/LiquidModules/Z"
  let accepted = parse_resource(path, {
    "CoolingCapacityWatts": null,
    "RatedThermalLossToAirWatts": 0,
    "EquipmentType": "VendorNewType",
  }).cooling_unit()
  assert_true(accepted.cooling_capacity_watts is Null)
  assert_eq(accepted.rated_thermal_loss_to_air_watts.value(), Some(0L))
  assert_eq(accepted.equipment_type.value(), Some("VendorNewType"))
  for
    body in [
      ({ "CoolingCapacityWatts": 1.5 } : Json),
      { "RatedThermalLossToAirWatts": "0" },
    ] {
    try parse_resource(path, body).cooling_unit() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected a malformed cooling unit rating to fail")
    }
  }
}
