///|
async test "facility and chassis use separate direct enclosure declarations" {
  let facility_uri = "/redfish/v1/Facilities/catalog/B"
  let rack = "/redfish/v1/Chassis/rack"
  let unavailable = "/redfish/v1/Chassis/unavailable"
  let enclosure = "/redfish/v1/Chassis/enclosure"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        facility_uri,
        {
          "Id": "B",
          "FacilityType": "Building",
          "Links": {
            "ContainsChassis": [link(enclosure), link(unavailable), link(rack)],
            "ContainsFacilities": [link("/redfish/v1/Facilities/catalog/A")],
          },
        },
      ),
      (
        rack,
        {
          "Id": "rack",
          "ChassisType": "Rack",
          "Links": {
            "Facility": link(facility_uri),
            "Contains": [link("/redfish/v1/Chassis/tray")],
          },
        },
      ),
      (enclosure, { "Id": "enclosure", "ChassisType": "Enclosure" }),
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
  let origin = client.get(rack).chassis_info()
  assert_eq(origin.facility_uri().value(), Some(facility_uri))
  assert_eq(reads, [rack])
  guard origin.facility(client) is Value(facility) else {
    fail("expected the chassis's declared facility")
  }
  assert_eq(facility.resource.uri, facility_uri)
  assert_eq(facility.facility_type.value(), Some("Building"))
  assert_eq(
    facility.contained_chassis_uris().value(),
    Some([enclosure, unavailable, rack]),
  )
  assert_eq(reads, [rack, facility_uri])
  let result = facility.contained_chassis(client)
  guard result.items is Value([a, b]) else {
    fail("expected the ordered readable chassis")
  }
  assert_eq([a.resource.uri, b.resource.uri], [enclosure, rack])
  assert_eq(a.chassis_type.value(), Some("Enclosure"))
  assert_true(a.facility_uri() is Missing)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [rack, facility_uri, enclosure, unavailable, rack])
}

///|
async test "neither physical declaration is inferred from an enclosure or facility descendant" {
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let facility_uri = "/redfish/v1/Facilities/catalog/B"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let tray = parse_resource("/redfish/v1/Chassis/tray", {
    "Facility": link(facility_uri),
    "Links": { "ContainedBy": link("/redfish/v1/Chassis/rack") },
  }).chassis_info()
  let null_place = parse_resource("/redfish/v1/Chassis/other", {
    "Links": { "Facility": null },
  }).chassis_info()
  let no_chassis = parse_resource(facility_uri, {
    "Links": {
      "ContainsFacilities": [link("/redfish/v1/Facilities/catalog/A")],
    },
  }).facility()
  let null_chassis = parse_resource(facility_uri, {
    "Links": { "ContainsChassis": null },
  }).facility()
  assert_true(
    tray.facility_uri() is Missing && tray.facility(client) is Missing,
  )
  assert_true(
    null_place.facility_uri() is Null && null_place.facility(client) is Null,
  )
  assert_true(no_chassis.contained_chassis_uris() is Missing)
  assert_true(null_chassis.contained_chassis_uris() is Null)
  assert_true(no_chassis.contained_chassis(client).items is Null)
  assert_true(null_chassis.contained_chassis(client).items is Null)
  assert_eq(reads, [])
}
