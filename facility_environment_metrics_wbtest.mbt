///|
async test "facility environment and outdoor readings keep separate links and expansion" {
  let site = "/redfish/v1/Facilities/catalog/B"
  let environment = site + "/Readings/facility"
  let ambient = site + "/Readings/outdoors"
  let sensor = site + "/Sensors/outdoor-temp"
  let link = fn(path : String) -> Json { { "@odata.id": Json::string(path) } }
  let archive = Client::from_inventory(
    Map([
      (
        site,
        {
          "FacilityType": "Building",
          "EnvironmentMetrics": link(environment),
          "AmbientMetrics": {
            "@odata.id": Json::string(ambient),
            "Id": "outdoors",
            "TemperatureCelsius": {
              "Reading": 0,
              "DataSourceUri": Json::string(sensor),
            },
            "HumidityPercent": { "Reading": null },
          },
        },
      ),
      (
        environment,
        {
          "Id": "facility",
          "TemperatureCelsius": { "Reading": 25.75 },
          "HumidityPercent": { "Reading": 40.5 },
        },
      ),
      (
        ambient,
        { "Id": "outdoors", "TemperatureCelsius": { "Reading": -1.25 } },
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
  assert_eq(reads, [site])
  guard owner.environment_metrics(client) is Value(facility) else {
    fail("expected the facility-scope reading")
  }
  assert_eq(facility.resource.uri, environment)
  assert_eq(
    facility.temperature_celsius.value().unwrap().reading.value(),
    Some(25.75),
  )
  assert_eq(
    facility.humidity_percent.value().unwrap().reading.value(),
    Some(40.5),
  )
  assert_eq(reads, [site, environment])
  guard owner.ambient_metrics(client) is Value(outdoor) else {
    fail("expected the expanded outdoor reading")
  }
  assert_eq(outdoor.resource.uri, ambient)
  let temperature = outdoor.temperature_celsius.value().unwrap()
  assert_eq(temperature.reading.value(), Some(0.0))
  assert_eq(temperature.data_source_uri().value(), Some(sensor))
  assert_true(outdoor.humidity_percent.value().unwrap().reading is Null)
  assert_eq(reads, [site, environment])
  guard owner.ambient_metrics(client) is Value(next) else {
    fail("expected a later explicit outdoor read")
  }
  assert_eq(
    next.temperature_celsius.value().unwrap().reading.value(),
    Some(-1.25),
  )
  assert_true(next.humidity_percent is Missing)
  assert_eq(reads, [site, environment, ambient])
}

///|
async test "a missing or null facility environment never borrows the other metric" {
  let site = "/redfish/v1/Facilities/catalog/B"
  let other = { "@odata.id": "/redfish/v1/Facilities/catalog/B/Readings/other" }
  let a = parse_resource(site, { "AmbientMetrics": other }).facility()
  let b = parse_resource(site, {
    "EnvironmentMetrics": other,
    "AmbientMetrics": null,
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
  assert_true(a.environment_metrics(client) is Missing)
  assert_true(b.ambient_metrics(client) is Null)
  assert_eq(reads, [])
}
