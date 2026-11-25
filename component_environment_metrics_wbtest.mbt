///|
async test "component environment metrics are scoped to each explicit owner independently" {
  let cpu = "/redfish/v1/Systems/node/Processors/cpu0"
  let dimm = "/redfish/v1/Systems/node/Memory/dimm0"
  let drive = "/redfish/v1/Chassis/rack/Drives/disk0"
  let controller = "/redfish/v1/Systems/node/Storage/array/Controllers/0"
  let sensor = "/redfish/v1/Chassis/rack/Sensors/temperature"
  let resources : Map[String, Json] = Map([])
  let cases = [
    (cpu, 57.25, 123.25),
    (dimm, 46.5, 5.25),
    (drive, 33.625, 8.125),
    (controller, 48.0, 11.5),
  ]
  let expected_reads : Array[String] = []
  for case_ in cases {
    let (owner, temperature, watts) = case_
    let environment = owner + "/Telemetry/environment"
    resources[owner] = {
      "EnvironmentMetrics": { "@odata.id": Json::string(environment) },
      "Metrics": { "@odata.id": Json::string(owner + "/Telemetry/unavailable") },
    }
    resources[environment] = {
      "TemperatureCelsius": {
        "Reading": @json.to_json(temperature),
        "DataSourceUri": Json::string(sensor),
      },
      "PowerWatts": { "Reading": @json.to_json(watts) },
    }
    expected_reads.push(owner)
    expected_reads.push(environment)
  }
  let snapshot = Client::from_inventory(resources)
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, uri, headers, budget) => {
      reads.push(uri)
      (snapshot.resource_get)(c, uri, headers, budget)
    },
  }
  let observed = [
    client.get(cpu).processor().environment_metrics(client),
    client.get(dimm).memory().environment_metrics(client),
    client.get(drive).drive().environment_metrics(client),
    client.get(controller).storage_controller().environment_metrics(client),
  ]
  for i, item in observed {
    let (owner, expected_temperature, expected_watts) = cases[i]
    guard item is Value(reader) &&
      reader.temperature_celsius is Value(temperature) &&
      reader.power_watts is Value(power) else {
      fail("expected each owner's own measurements")
    }
    assert_eq(reader.resource.uri, owner + "/Telemetry/environment")
    assert_eq(temperature.reading.value(), Some(expected_temperature))
    assert_eq(power.reading.value(), Some(expected_watts))
    assert_eq(temperature.data_source_uri().value(), Some(sensor))
  }
  assert_eq(reads, expected_reads)
}

///|
async test "component environment and specialized metrics consume their own inline resources" {
  let cpu = "/redfish/v1/Systems/node/Processors/cpu0"
  let environment = cpu + "/Telemetry/environment"
  let metrics = cpu + "/Telemetry/specific"
  let snapshot = Client::from_inventory(
    Map([
      (environment, { "TemperatureCelsius": { "Reading": 30 } }),
      (metrics, { "OperatingSpeedMHz": 2700 }),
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
  assert_true(
    parse_resource(cpu, {}).memory().environment_metrics(client) is Missing,
  )
  assert_true(
    parse_resource(cpu, { "EnvironmentMetrics": null })
    .drive()
    .environment_metrics(client)
    is Null,
  )
  let owner = parse_resource(cpu, {
    "EnvironmentMetrics": {
      "@odata.id": Json::string(environment),
      "Id": "environment",
      "TemperatureCelsius": { "Reading": 25 },
    },
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "specific",
      "OperatingSpeedMHz": 2300,
    },
  }).processor()
  guard owner.metrics(client) is Value(cpu_inline) &&
    owner.environment_metrics(client) is Value(env_inline) &&
    env_inline.temperature_celsius is Value(first) else {
    fail("expected each independent inline resource")
  }
  assert_eq(cpu_inline.operating_speed_mhz.value(), Some(2300L))
  assert_eq(first.reading.value(), Some(25.0))
  assert_true(reads.is_empty())
  guard owner.environment_metrics(client) is Value(env_linked) &&
    env_linked.temperature_celsius is Value(second) &&
    owner.metrics(client) is Value(cpu_linked) else {
    fail("expected each independent linked resource")
  }
  assert_eq(cpu_linked.operating_speed_mhz.value(), Some(2700L))
  assert_eq(second.reading.value(), Some(30.0))
  assert_eq(reads, [environment, metrics])
}
