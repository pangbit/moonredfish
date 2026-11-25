///|
async test "facility summaries read declared pages only and keep a partial list" {
  let root_uri = "/redfish/v1/"
  let catalog = "/redfish/v1/Facilities/catalog"
  let second_page = catalog + "?cursor=next"
  let building = catalog + "/B"
  let missing = catalog + "/unavailable"
  let future = catalog + "/A"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (root_uri, { "Facilities": link(catalog) }),
      (
        catalog,
        {
          "Members": [link(building), link(missing)],
          "Members@odata.nextLink": Json::string(second_page),
        },
      ),
      (second_page, { "Members": [link(future)] }),
      (
        building,
        {
          "Id": "B",
          "Name": "Demo building",
          "FacilityType": "Building",
          "Status": {
            "Health": "OK",
            "HealthRollup": "Warning",
            "State": "Enabled",
          },
          "EnvironmentMetrics": link(building + "/Environment"),
          "Links": { "ContainsChassis": [link("/redfish/v1/Chassis/rack")] },
        },
      ),
      (
        future,
        {
          "Id": "A",
          "FacilityType": "VendorStructure",
          "Status": { "Health": null },
          "PowerDomains": link(future + "/PowerDomains"),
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
  let root = client.service_root()
  assert_eq(reads, [root_uri])
  let collection = client.list_facilities(root)
  guard collection.items is Value([first, second]) else {
    fail("expected readable facilities on both pages")
  }
  assert_eq([first.resource.uri, second.resource.uri], [building, future])
  assert_eq(first.resource.name, Some("Demo building"))
  assert_eq(first.facility_type.value(), Some("Building"))
  let health = first.status.value().unwrap()
  assert_eq(health.health.value(), Some("OK"))
  assert_eq(health.health_rollup.value(), Some("Warning"))
  assert_eq(health.state.value(), Some("Enabled"))
  assert_eq(second.facility_type.value(), Some("VendorStructure"))
  assert_true(second.status.value().unwrap().health is Null)
  assert_eq(collection.failures.length(), 1)
  assert_true(collection.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [root_uri, catalog, second_page, building, missing, future])
  assert_eq(client.get_facility(future).resource.uri, future)
  assert_eq(reads, [
    root_uri, catalog, second_page, building, missing, future, future,
  ])
}

///|
async test "facilities are not inferred from a nested link or absent declaration" {
  let catalog = "/redfish/v1/Facilities/known"
  let room = catalog + "/room"
  let archive = Client::from_inventory(
    Map([
      (catalog, { "Members": [{ "@odata.id": Json::string(room) }] }),
      (room, { "Id": "room", "FacilityType": "Room" }),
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
  let absent = parse_resource("/redfish/v1/", {
    "Links": { "Facilities": { "@odata.id": "/redfish/v1/Facilities/catalog" } },
  })
  let unset = parse_resource("/redfish/v1/", { "Facilities": null })
  assert_true(client.list_facilities(absent).items is Null)
  assert_true(client.list_facilities(unset).items is Null)
  assert_true(reads.is_empty())
  let missing = parse_resource("/redfish/v1/Facilities/0", {}).facility()
  let explicit = parse_resource("/redfish/v1/Facilities/1", {
    "FacilityType": null,
    "Status": null,
  }).facility()
  assert_true(missing.facility_type is Missing && missing.status is Missing)
  assert_true(explicit.facility_type is Null && explicit.status is Null)
  let supplied = client.list_referenced_facilities(catalog)
  guard supplied.items is Value([item]) else {
    fail("expected one room from the explicitly supplied collection")
  }
  assert_eq(item.resource.uri, room)
  assert_eq(item.facility_type.value(), Some("Room"))
  assert_eq(reads, [catalog, room])
}
