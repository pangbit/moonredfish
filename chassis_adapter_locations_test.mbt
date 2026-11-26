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
