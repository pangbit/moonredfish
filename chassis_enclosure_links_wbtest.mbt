///|
async test "only declared direct chassis parents and children are read" {
  let rack = "/redfish/v1/Chassis/rack"
  let tray = "/redfish/v1/Chassis/Inventory/tray"
  let unavailable = "/redfish/v1/Chassis/Inventory/unavailable"
  let sled = "/redfish/v1/Chassis/Inventory/sled"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        rack,
        {
          "Id": "rack",
          "ChassisType": "Rack",
          "Links": {
            "Contains": [link(tray), link(unavailable), link(sled)],
            "ContainedBy": link("/redfish/v1/Chassis/floor"),
          },
        },
      ),
      (
        tray,
        {
          "Id": "tray",
          "ChassisType": "Enclosure",
          "Links": {
            "ContainedBy": link(rack),
            "Contains": [link("/redfish/v1/Chassis/grandchild")],
          },
        },
      ),
      (sled, { "Id": "sled", "ChassisType": "Sled" }),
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
  let origin = client.get(tray).chassis_info()
  assert_eq(origin.parent_chassis_uri().value(), Some(rack))
  assert_eq(reads, [tray])
  guard origin.parent_chassis(client) is Value(parent) else {
    fail("expected explicitly named rack outside the tray's URI prefix")
  }
  assert_eq(parent.resource.uri, rack)
  assert_eq(parent.chassis_type.value(), Some("Rack"))
  assert_eq(
    parent.child_chassis_uris().value(),
    Some([tray, unavailable, sled]),
  )
  assert_eq(reads, [tray, rack])
  let children = parent.child_chassis(client)
  guard children.items is Value([a, b]) else {
    fail("expected ordered direct children only")
  }
  assert_eq([a.resource.uri, b.resource.uri], [tray, sled])
  assert_true(b.parent_chassis_uri() is Missing)
  assert_eq(children.failures.length(), 1)
  assert_true(children.failures.get(unavailable) is Some(HttpStatus(404)))
  assert_eq(reads, [tray, rack, tray, unavailable, sled])
}

///|
async test "chassis location absence does not infer a parent from the URI or facility" {
  let archive = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let a = parse_resource("/redfish/v1/Chassis/rack/0", {
    "Contains": [{ "@odata.id": "/redfish/v1/Chassis/0" }],
    "Links": { "Facility": { "@odata.id": "/redfish/v1/Facilities/site" } },
  }).chassis_info()
  let b = parse_resource("/redfish/v1/Chassis/rack/1", {
    "Links": { "ContainedBy": null, "Contains": null },
  }).chassis_info()
  let c = parse_resource("/redfish/v1/Chassis/rack/2", {
    "Links": { "Contains": [] },
  }).chassis_info()
  assert_true(a.parent_chassis_uri() is Missing)
  assert_true(a.parent_chassis(client) is Missing)
  assert_true(a.child_chassis_uris() is Missing)
  assert_true(b.parent_chassis_uri() is Null)
  assert_true(b.parent_chassis(client) is Null)
  assert_true(b.child_chassis_uris() is Null)
  assert_true(c.child_chassis_uris() is Value([]))
  assert_true(a.child_chassis(client).items is Null)
  assert_true(b.child_chassis(client).items is Null)
  assert_true(c.child_chassis(client).items is Null)
  assert_eq(reads, [])
}
