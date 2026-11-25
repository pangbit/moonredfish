///|
async test "leak detection groups retain reported order and state without reading sensors or detectors" {
  let rack = "/redfish/v1/Chassis/rack"
  let thermal = rack + "/ThermalSubsystem"
  let detection = thermal + "/Telemetry/leak-status"
  let detector_uri = rack + "/LeakDetectors/return"
  let humidity_uri = rack + "/Sensors/humidity"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (rack, { "ThermalSubsystem": link(thermal) }),
      (thermal, { "LeakDetection": link(detection) }),
      (
        detection,
        {
          "Id": "status",
          "Status": { "Health": "Warning" },
          "LeakDetectors": link(detection + "/LeakDetectors"),
          "LeakDetectorGroups": [
            {
              "GroupName": "Loop return",
              "Status": { "Health": "Warning" },
              "HumidityPercent": {
                "Reading": 42.25,
                "DataSourceUri": Json::string(humidity_uri),
              },
              "Detectors@odata.count": 4,
              "Detectors": [
                {
                  "DetectorState": "Critical",
                  "DeviceName": "Return sensor",
                  "DataSourceUri": Json::string(detector_uri),
                  "PhysicalContext": "LiquidOutlet",
                  "PhysicalSubContext": "Output",
                },
                {
                  "DetectorState": "Unavailable",
                  "DeviceName": "Inlet detector",
                },
                { "DetectorState": null },
              ],
            },
            {
              "GroupName": "Unreported loop",
              "HumidityPercent": null,
              "Detectors": [],
            },
          ],
        },
      ),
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
  guard client.thermal_subsystem(client.get(rack)) is Value(owner) &&
    client.leak_detection(owner) is Value(summary) &&
    summary.groups is Value([known, unknown]) &&
    known.detectors is Value([first, second, third]) &&
    known.humidity_percent is Value(humidity) &&
    summary.status is Value(summary_status) &&
    known.status is Value(group_status) else {
    fail("expected advertised observations")
  }
  assert_eq(summary.resource.uri, detection)
  assert_eq(summary_status.health.value(), Some("Warning"))
  assert_eq(group_status.health.value(), Some("Warning"))
  assert_eq([known.group_name.value(), unknown.group_name.value()], [
    Some("Loop return"),
    Some("Unreported loop"),
  ])
  assert_eq(known.reported_detector_count.value(), Some(4))
  assert_true(
    unknown.detectors is Value([]) && unknown.reported_detector_count is Missing,
  )
  assert_true(unknown.humidity_percent is Null && unknown.status is Missing)
  assert_eq(humidity.reading.value(), Some(42.25))
  assert_eq(humidity.data_source_uri().value(), Some(humidity_uri))
  assert_eq(first.state.value(), Some("Critical"))
  assert_eq(first.device_name.value(), Some("Return sensor"))
  assert_eq(first.physical_context.value(), Some("LiquidOutlet"))
  assert_eq(first.physical_sub_context.value(), Some("Output"))
  assert_eq(first.data_source_uri.value(), Some(detector_uri))
  assert_eq(second.state.value(), Some("Unavailable"))
  assert_true(second.data_source_uri is Missing && third.state is Null)
  assert_eq(client.get_leak_detection(detection).resource.uri, detection)
  assert_eq(reads, [rack, thermal, detection, detection])
}

///|
async test "leak detection summary distinguishes absent, null and expanded empty groups" {
  let thermal = "/redfish/v1/Chassis/rack/ThermalSubsystem"
  let detection = thermal + "/Telemetry/leak-status"
  let client = Client::from_inventory(Map([]))
  assert_true(client.leak_detection(parse_resource(thermal, {})) is Missing)
  assert_true(
    client.leak_detection(parse_resource(thermal, { "LeakDetection": null }))
    is Null,
  )
  let owner = parse_resource(thermal, {
    "LeakDetection": {
      "@odata.id": Json::string(detection),
      "Id": "status",
      "LeakDetectorGroups": [],
    },
  })
  guard client.leak_detection(owner) is Value(summary) else {
    fail("expected inline empty list")
  }
  assert_true(summary.groups is Value([]) && summary.status is Missing)
  try client.leak_detection(owner) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected linked read after consuming the inline result")
  }
}

///|
test "leak detection does not coerce malformed states or detectors" {
  let path = "/redfish/v1/Chassis/rack/ThermalSubsystem/LeakDetection"
  for
    json in [
      ({ "LeakDetectorGroups": [null] } : Json),
      { "LeakDetectorGroups": [{ "Detectors@odata.count": -1 }] },
      { "LeakDetectorGroups": [{ "Detectors": [{ "DetectorState": true }] }] },
    ] {
    try parse_resource(path, json).leak_detection() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected invalid group response to fail")
    }
  }
}
