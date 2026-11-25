///|
async test "component environment metrics are scoped to each explicit owner independently" {
  let cpu = "/redfish/v1/Systems/node/Processors/cpu0"
  let dimm = "/redfish/v1/Systems/node/Memory/dimm0"
  let drive = "/redfish/v1/Chassis/rack/Drives/disk0"
  let controller = "/redfish/v1/Systems/node/Storage/array/Controllers/0"
  let adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/0"
  let port = adapter + "/Ports/0"
  let pcie = "/redfish/v1/Chassis/rack/PCIeDevices/card"
  let sensor = "/redfish/v1/Chassis/rack/Sensors/temperature"
  let resources : Map[String, Json] = Map([])
  let cases = [
    (cpu, 57.25, 123.25),
    (dimm, 46.5, 5.25),
    (drive, 33.625, 8.125),
    (controller, 48.0, 11.5),
    (adapter, 49.75, 8.5),
    (port, 43.25, 1.25),
    (pcie, 46.25, 14.5),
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
    client.get(adapter).network_adapter().environment_metrics(client),
    client.get(port).port().environment_metrics(client),
    client.get(pcie).pcie_device().environment_metrics(client),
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

///|
async test "network adapter and port environment links are optional and consume inline readings independently" {
  let adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/0"
  let port = adapter + "/Ports/0"
  let adapter_env = adapter + "/Telemetry/environment"
  let port_env = port + "/Telemetry/environment"
  let fake = Client::from_inventory(
    Map([
      (adapter_env, { "TemperatureCelsius": { "Reading": 49.75 } }),
      (port_env, { "TemperatureCelsius": { "Reading": 43.25 } }),
    ]),
  )
  let reads : Array[String] = []
  let client = {
    ..fake,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (fake.resource_get)(c, path, headers, budget)
    },
  }
  assert_true(
    parse_resource(adapter, {}).network_adapter().environment_metrics(client)
    is Missing,
  )
  assert_true(
    parse_resource(port, { "EnvironmentMetrics": null })
    .port()
    .environment_metrics(client)
    is Null,
  )
  let owner = parse_resource(adapter, {
    "EnvironmentMetrics": {
      "@odata.id": Json::string(adapter_env),
      "Id": "saved",
      "TemperatureCelsius": { "Reading": 48.5 },
    },
  }).network_adapter()
  let physical = parse_resource(port, {
    "EnvironmentMetrics": {
      "@odata.id": Json::string(port_env),
      "Id": "saved",
      "TemperatureCelsius": { "Reading": 0 },
    },
  }).port()
  guard owner.environment_metrics(client) is Value(a) &&
    physical.environment_metrics(client) is Value(b) else {
    fail("expected both owner-specific expanded readings")
  }
  assert_eq(a.temperature_celsius.value().unwrap().reading.value(), Some(48.5))
  assert_eq(b.temperature_celsius.value().unwrap().reading.value(), Some(0.0))
  assert_eq(reads, [])
  guard owner.environment_metrics(client) is Value(c) &&
    physical.environment_metrics(client) is Value(d) else {
    fail("expected both owner-specific linked readings")
  }
  assert_eq(c.temperature_celsius.value().unwrap().reading.value(), Some(49.75))
  assert_eq(d.temperature_celsius.value().unwrap().reading.value(), Some(43.25))
  assert_eq(reads, [adapter_env, port_env])
}

///|
async test "a PCIe device does not substitute chassis or negotiated link data for environment metrics" {
  let card = "/redfish/v1/Chassis/rack/PCIeDevices/card"
  let uri = card + "/Telemetry/environment"
  let chassis = "/redfish/v1/Chassis/rack"
  let snapshot = Client::from_inventory(
    Map([(uri, { "TemperatureCelsius": { "Reading": 46.25 } })]),
  )
  let reads : Array[String] = []
  let client = {
    ..snapshot,
    resource_get: (c, path, headers, budget) => {
      reads.push(path)
      (snapshot.resource_get)(c, path, headers, budget)
    },
  }
  let absent = parse_resource(card, {
    "Links": { "Chassis": [{ "@odata.id": Json::string(chassis) }] },
    "PCIeInterface": { "LanesInUse": 8 },
  }).pcie_device()
  let explicit = parse_resource(card, { "EnvironmentMetrics": null }).pcie_device()
  assert_true(absent.environment_metrics(client) is Missing)
  assert_true(explicit.environment_metrics(client) is Null)
  let owner = parse_resource(card, {
    "EnvironmentMetrics": {
      "@odata.id": Json::string(uri),
      "Id": "expanded",
      "TemperatureCelsius": { "Reading": 0 },
    },
  }).pcie_device()
  guard owner.environment_metrics(client) is Value(first) else {
    fail("expected the expanded card reading")
  }
  assert_eq(
    first.temperature_celsius.value().unwrap().reading.value(),
    Some(0.0),
  )
  assert_eq(reads, [])
  guard owner.environment_metrics(client) is Value(second) else {
    fail("expected only the card's own declared metrics")
  }
  assert_eq(
    second.temperature_celsius.value().unwrap().reading.value(),
    Some(46.25),
  )
  assert_eq(reads, [uri])
}
