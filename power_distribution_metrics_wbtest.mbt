///|
async test "distribution metrics preserve exact reported W VA energy and owner-local linkage" {
  let owner = "/redfish/v1/PowerEquipment/site/Rack/B"
  let metrics = owner + "/Telemetry/live"
  let watts = owner + "/Sensors/total-watts"
  let energy = owner + "/Sensors/energy"
  let snapshot = Client::from_inventory(
    Map([
      (
        owner,
        {
          "Id": "B",
          "PowerCapacityVA": 6000,
          "Metrics": {
            "@odata.id": Json::string(metrics),
            "Id": "live",
            "PowerWatts": {
              "Reading": 0,
              "ApparentVA": 125.5,
              "DataSourceUri": Json::string(watts),
            },
            "EnergykWh": {
              "Reading": 0.25,
              "LifetimeReading": 25.5,
              "DataSourceUri": Json::string(energy),
            },
            "PowerLoadPercent": { "Reading": 3.25 },
            "TemperatureCelsius": { "Reading": 31.2 },
            "AmbientTemperatureCelsius": null,
            "HumidityPercent": { "Reading": 41 },
            "AbsoluteHumidity": { "Reading": 8.2 },
            "Actions": {
              "#PowerDistributionMetrics.ResetMetrics": {
                "target": "/redfish/v1/PowerEquipment/Actions/ignored",
              },
            },
          },
        },
      ),
      (
        metrics,
        {
          "Id": "live",
          "PowerWatts": { "Reading": 215, "ApparentVA": null },
          "EnergykWh": null,
        },
      ),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let unit = client.get_power_distribution(owner)
  assert_eq(unit.power_capacity_va.value(), Some(6000UL))
  guard unit.metrics(client) is Value(inline) &&
    inline.power_watts is Value(active) &&
    inline.energy_kwh is Value(interval) &&
    inline.power_load_percent is Value(load) &&
    inline.temperature_celsius is Value(temp) &&
    inline.humidity_percent is Value(relative) &&
    inline.absolute_humidity_g_per_m3 is Value(absolute) else {
    fail("expected the unit's own supplied measurements")
  }
  assert_eq(inline.resource.uri, metrics)
  assert_eq([active.reading.value(), inline.apparent_power_va().value()], [
    Some(0.0),
    Some(125.5),
  ])
  assert_eq([interval.reading.value(), inline.lifetime_energy_kwh().value()], [
    Some(0.25),
    Some(25.5),
  ])
  assert_eq(
    [active.data_source_uri().value(), interval.data_source_uri().value()],
    [Some(watts), Some(energy)],
  )
  assert_eq(
    [
      load.reading.value(),
      temp.reading.value(),
      relative.reading.value(),
      absolute.reading.value(),
    ],
    [Some(3.25), Some(31.2), Some(41.0), Some(8.2)],
  )
  assert_true(inline.ambient_temperature_celsius is Null)
  assert_eq(reads, [owner])
  guard unit.metrics(client) is Value(fresh) &&
    fresh.power_watts is Value(reported) else {
    fail("expected the advertised metrics on explicit refresh")
  }
  assert_eq(reported.reading.value(), Some(215.0))
  assert_true(
    fresh.apparent_power_va() is Null && fresh.lifetime_energy_kwh() is Null,
  )
  assert_true(fresh.power_load_percent is Missing)
  assert_eq(
    client.get_power_distribution_metrics(metrics).resource.uri,
    metrics,
  )
  assert_eq(reads, [owner, metrics, metrics])
}

///|
async test "missing and null distribution metrics never derive measurements from a rating" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/A"
  let snapshot = Client::from_inventory(Map([]))
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let missing = parse_resource(path, { "PowerCapacityVA": 6000 }).power_distribution()
  let unreported = parse_resource(path, { "Metrics": null }).power_distribution()
  assert_true(missing.metrics(client) is Missing)
  assert_true(unreported.metrics(client) is Null)
  assert_eq(reads, [])
}

///|
test "distribution excerpt accessors keep missing and null forms distinct" {
  let path = "/redfish/v1/PowerEquipment/site/Rack/B/Telemetry/live"
  let metrics = parse_resource(path, {
    "PowerWatts": { "Reading": 0 },
    "EnergykWh": { "LifetimeReading": null },
  }).power_distribution_metrics()
  assert_true(metrics.apparent_power_va() is Missing)
  assert_true(metrics.lifetime_energy_kwh() is Null)
  let invalid = parse_resource(path, { "PowerWatts": { "ApparentVA": "125" } }).power_distribution_metrics()
  try invalid.apparent_power_va() catch {
    InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected typed accessor to reject a nonnumeric apparent reading")
  }
}
