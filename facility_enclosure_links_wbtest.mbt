///|
async test "facility containment uses only separately declared immediate parent and children" {
  let building = "/redfish/v1/Facilities/catalog/B"
  let room = "/redfish/v1/Facilities/Inventory/room"
  let missing = "/redfish/v1/Facilities/Inventory/unavailable"
  let floor = "/redfish/v1/Facilities/Inventory/floor"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        building,
        {
          "Id": "B",
          "FacilityType": "Building",
          "Links": {
            "ContainedByFacility": link("/redfish/v1/Facilities/campus"),
            "ContainsFacilities": [link(room), link(missing), link(floor)],
            "ContainsChassis": [link("/redfish/v1/Chassis/rack")],
          },
        },
      ),
      (
        room,
        {
          "Id": "room",
          "FacilityType": "Room",
          "Links": {
            "ContainedByFacility": link(building),
            "ContainsFacilities": [link("/redfish/v1/Facilities/room-next")],
          },
        },
      ),
      (
        floor,
        {
          "Id": "floor",
          "FacilityType": "Floor",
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
  let start = client.get_facility(room)
  assert_eq(start.parent_facility_uri().value(), Some(building))
  assert_eq(reads, [room])
  guard start.parent_facility(client) is Value(parent) else {
    fail("expected the building directly declared by the room")
  }
  assert_eq(parent.resource.uri, building)
  assert_eq(parent.facility_type.value(), Some("Building"))
  assert_eq(parent.child_facility_uris().value(), Some([room, missing, floor]))
  assert_eq(reads, [room, building])
  let children = parent.child_facilities(client)
  guard children.items is Value([a, b]) else {
    fail("expected only directly declared and readable facilities")
  }
  assert_eq([a.resource.uri, b.resource.uri], [room, floor])
  assert_eq(b.status.value().unwrap().health.value(), Some("Warning"))
  assert_true(b.parent_facility_uri() is Missing)
  assert_eq(children.failures.length(), 1)
  assert_true(children.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [room, building, room, missing, floor])
}

///|
async test "facility enclosure links do not guess from URI or other categories" {
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource("/redfish/v1/Facilities/site/room", {
    "ContainsFacilities": [{ "@odata.id": "/redfish/v1/Facilities/elsewhere" }],
    "Links": {
      "ContainsChassis": [{ "@odata.id": "/redfish/v1/Chassis/rack" }],
    },
  }).facility()
  let unset = parse_resource("/redfish/v1/Facilities/site/floor", {
    "Links": { "ContainedByFacility": null, "ContainsFacilities": null },
  }).facility()
  let empty = parse_resource("/redfish/v1/Facilities/site/other", {
    "Links": { "ContainsFacilities": [] },
  }).facility()
  assert_true(absent.parent_facility_uri() is Missing)
  assert_true(unset.parent_facility_uri() is Null)
  assert_true(absent.child_facility_uris() is Missing)
  assert_true(unset.child_facility_uris() is Null)
  assert_true(empty.child_facility_uris() is Value([]))
  assert_true(absent.parent_facility(client) is Missing)
  assert_true(unset.parent_facility(client) is Null)
  assert_true(absent.child_facilities(client).items is Null)
  assert_true(unset.child_facilities(client).items is Null)
  assert_true(empty.child_facilities(client).items is Null)
  assert_eq(reads, [])
}
