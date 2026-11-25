///|
async test "facility cooling roles read just their own declared summaries" {
  let site = "/redfish/v1/Facilities/site"
  let first = "/redfish/v1/ThermalEquipment/CDUs/0"
  let unavailable = "/redfish/v1/ThermalEquipment/CDUs/unavailable"
  let second = "/redfish/v1/ThermalEquipment/CDUs/1"
  let loop_uri = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
  let immersion = "/redfish/v1/ThermalEquipment/ImmersionUnits/0"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        site,
        {
          "Links": {
            "CDUs": [link(first), link(unavailable), link(second)],
            "CoolingLoops": [link(loop_uri)],
            "ImmersionUnits": [link(immersion)],
            "ContainsFacilities": [link("/redfish/v1/Facilities/other")],
          },
        },
      ),
      (
        first,
        {
          "Id": "0",
          "EquipmentType": "CDU",
          "Pumps": link(first + "/Pumps"),
          "Status": { "Health": "OK" },
        },
      ),
      (second, { "Id": "1" }),
      (
        loop_uri,
        {
          "Id": "0",
          "CoolantType": "Water",
          "CoolantLevelPercent": { "Reading": 0 },
        },
      ),
      (
        immersion,
        {
          "Id": "0",
          "EquipmentType": "ImmersionUnit",
          "Status": { "Health": "Warning" },
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let owner = client.get_facility(site)
  assert_eq(owner.cdu_uris().value(), Some([first, unavailable, second]))
  assert_eq(owner.cooling_loop_uris().value(), Some([loop_uri]))
  assert_eq(owner.immersion_unit_uris().value(), Some([immersion]))
  assert_eq(reads, [site])
  let units = owner.cdus(client)
  guard units.items is Value([a, b]) else { fail("expected two readable CDUs") }
  assert_eq([a.resource.uri, b.resource.uri], [first, second])
  assert_eq(a.equipment_type.value(), Some("CDU"))
  assert_true(b.equipment_type is Missing)
  assert_eq(units.failures.length(), 1)
  assert_true(units.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [site, first, unavailable, second])
  guard owner.cooling_loops(client).items is Value([l]) else {
    fail("expected the separately declared cooling loop")
  }
  assert_eq(l.resource.uri, loop_uri)
  assert_eq(l.coolant_level_percent.value().unwrap().reading.value(), Some(0.0))
  guard owner.immersion_units(client).items is Value([i]) else {
    fail("expected the separately declared immersion unit")
  }
  assert_eq(i.resource.uri, immersion)
  assert_eq(i.resource.id, a.resource.id)
  assert_eq(i.status.value().unwrap().health.value(), Some("Warning"))
  assert_eq(reads, [site, first, unavailable, second, loop_uri, immersion])
}

///|
async test "facility does not infer or mix missing, null or empty cooling roles" {
  let owner = parse_resource("/redfish/v1/Facilities/site", {
    "CDUs": [{ "@odata.id": "/redfish/v1/ThermalEquipment/CDUs/0" }],
    "Links": {
      "CoolingLoops": null,
      "ImmersionUnits": [],
      "ContainsFacilities": [{ "@odata.id": "/redfish/v1/Facilities/other" }],
    },
  }).facility()
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(owner.cdu_uris() is Missing)
  assert_true(owner.cooling_loop_uris() is Null)
  assert_true(owner.immersion_unit_uris() is Value([]))
  assert_true(owner.cdus(client).items is Null)
  assert_true(owner.cooling_loops(client).items is Null)
  assert_true(owner.immersion_units(client).items is Null)
  assert_eq(reads, [])
}
