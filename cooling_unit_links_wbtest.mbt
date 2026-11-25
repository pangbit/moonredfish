///|
async test "cooling unit singleton observations stay with their advertised resource and are lazy" {
  let owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
  let assembly = owner + "/Parts/catalog"
  let metrics = owner + "/Telemetry/live"
  let leak = owner + "/Telemetry/spill"
  let sensor = owner + "/Sensors/temperature"
  let detector_source = owner + "/LeakDetectors/tray"
  let image = assembly + "/drawing"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Id": "B",
          "Assembly": link(assembly),
          "EnvironmentMetrics": {
            "@odata.id": Json::string(metrics),
            "Id": "live",
            "TemperatureCelsius": {
              "Reading": 21.5,
              "DataSourceUri": Json::string(sensor),
            },
          },
          "LeakDetection": link(leak),
          "Links": { "Chassis": [link("/redfish/v1/Chassis/other")] },
        },
      ),
      (
        assembly,
        {
          "Assemblies": [
            {
              "MemberId": "0",
              "Model": "Demo liquid module FRU",
              "BinaryDataURI": Json::string(image),
            },
          ],
        },
      ),
      (metrics, { "Id": "live", "TemperatureCelsius": { "Reading": 22 } }),
      (
        leak,
        {
          "LeakDetectorGroups": [
            {
              "GroupName": "Liquid module tray",
              "Detectors": [
                { "DetectorState": "OK", "DataSourceUri": Json::string(detector_source) },
              ],
              "Status": { "Health": "Warning" },
            },
          ],
          "Status": { "Health": "OK" },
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
  let unit = client.get_cooling_unit(owner)
  assert_eq(reads, [owner])
  guard unit.environment_metrics(client) is Value(inlined) &&
    inlined.temperature_celsius is Value(ambient) else {
    fail("expected the cooling unit's expanded local temperature")
  }
  assert_eq(inlined.resource.uri, metrics)
  assert_eq(ambient.reading.value(), Some(21.5))
  assert_eq(ambient.data_source_uri().value(), Some(sensor))
  assert_eq(reads, [owner])
  guard unit.assembly(client) is Value(catalog) &&
    catalog.members is Value([part]) else {
    fail("expected the explicitly linked unit part")
  }
  assert_eq(catalog.resource.uri, assembly)
  assert_eq(part.model.value(), Some("Demo liquid module FRU"))
  assert_eq(part.binary_data_uri.value(), Some(image))
  guard unit.leak_detection(client) is Value(summary) &&
    summary.groups is Value([group]) &&
    group.detectors is Value([detector]) &&
    group.status is Value(group_health) &&
    summary.status is Value(summary_health) else {
    fail("expected reported unit leak detection group and summary")
  }
  assert_eq(summary.resource.uri, leak)
  assert_eq(summary_health.health.value(), Some("OK"))
  assert_eq(group_health.health.value(), Some("Warning"))
  assert_eq(detector.state.value(), Some("OK"))
  assert_eq(detector.data_source_uri.value(), Some(detector_source))
  guard unit.environment_metrics(client) is Value(fresh) &&
    fresh.temperature_celsius is Value(reported) else {
    fail("expected the explicitly linked metrics on the second read")
  }
  assert_eq(reported.reading.value(), Some(22.0))
  assert_eq(reads, [owner, assembly, leak, metrics])
}

///|
async test "missing null and unavailable cooling unit singleton links remain separate" {
  let path = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
  let leak = path + "/Telemetry/unavailable"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let unit = parse_resource(path, {
    "Assembly": null,
    "LeakDetection": { "@odata.id": Json::string(leak) },
  }).cooling_unit()
  assert_true(unit.assembly(client) is Null)
  assert_true(unit.environment_metrics(client) is Missing)
  assert_eq(reads, [])
  try unit.leak_detection(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the advertised unavailable leak detection summary")
  }
  assert_eq(reads, [leak])
}
