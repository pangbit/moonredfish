///|
async test "sensor and manager service locations belong to the reporting resource" {
  let rack = "/redfish/v1/Chassis/rack"
  let sensors = rack + "/Sensors"
  let board = sensors + "/board"
  let probe = sensors + "/probe"
  let bmc = "/redfish/v1/Managers/bmc"
  let standby = "/redfish/v1/Managers/standby"
  let entry = bmc + "/LogServices/events/Entries/1"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let loc = fn(label : String, context : String) -> Json {
    {
      "PartLocation": { "ServiceLabel": Json::string(label) },
      "PartLocationContext": Json::string(context),
    }
  }
  let client = @moonredfish.Client::from_inventory(
    Map([
      (rack, { "Location": loc("RACK-4", "Room 4"), "Sensors": link(sensors) }),
      (sensors, { "Members": [link(board), link(probe)] }),
      (
        board,
        { "Location": loc(" TS 1 ", "Board edge"), "RelatedItem": [link(rack)] },
      ),
      (
        probe,
        { "PhysicalContext": "SystemBoard", "RelatedItem": [link(board)] },
      ),
      (
        bmc,
        {
          "Location": loc("BMC 2", "Rear tray"),
          "Links": { "ManagerInChassis": link(rack) },
        },
      ),
      (standby, { "Links": { "ManagerInChassis": link(rack) } }),
      (entry, { "Links": { "OriginOfCondition": link(probe) } }),
    ]),
  )
  let chassis = client.get(rack).chassis_info()
  let result = chassis.sensors(client)
  guard result.items is Value([a, b]) && result.failures.is_empty() else {
    fail("expected both saved sensors")
  }
  guard chassis.location() is Value(enclosure) &&
    a.location() is Value(sensor) &&
    client.get(bmc).manager_info().location() is Value(manager) else {
    fail("expected three declared locations")
  }
  assert_true(
    enclosure.service_label is Value("RACK-4") &&
    enclosure.part_location_context is Value("Room 4"),
  )
  assert_true(
    sensor.service_label is Value(" TS 1 ") &&
    sensor.part_location_context is Value("Board edge"),
  )
  assert_true(
    manager.service_label is Value("BMC 2") &&
    manager.part_location_context is Value("Rear tray"),
  )
  let origin = client.get(entry).log_entry().origin_of_condition()
  assert_eq(origin.uri.value(), Some(b.resource.uri))
  assert_true(b.location() is Missing)
  let other = client.get(standby).manager_info()
  assert_eq(other.containing_chassis_uri().value(), Some(rack))
  assert_true(other.location() is Missing)
}

///|
test "sensor and manager distinguish null, empty objects and empty labels" {
  let sensor = "/redfish/v1/Chassis/rack/Sensors/probe"
  let manager = "/redfish/v1/Managers/standby"
  for path in [sensor, manager] {
    let read = fn(
      body : Json,
    ) -> @moonredfish.Field[@moonredfish.ComponentLocation] raise @moonredfish.RedfishError {
      let resource = @moonredfish.parse_resource(path, body)
      if path == sensor {
        resource.sensor().location()
      } else {
        resource.manager_info().location()
      }
    }
    assert_true(read({ "Location": null }) is Null)
    guard read({ "Location": {} }) is Value(empty) else {
      fail("expected an empty location")
    }
    assert_true(
      empty.service_label is Missing && empty.part_location_context is Missing,
    )
    guard read({
        "Location": {
          "PartLocation": { "ServiceLabel": "" },
          "PartLocationContext": null,
        },
      })
      is Value(part) else {
      fail("expected a partial location")
    }
    assert_true(
      part.service_label is Value("") && part.part_location_context is Null,
    )
  }
}
