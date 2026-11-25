///|
async test "processor metrics preserve selected distinct fields and exact counters" {
  let processor = "/redfish/v1/Systems/node/Processors/cpu0"
  let metrics = processor + "/Telemetry/current"
  let source = "/redfish/v1/Chassis/rack/Sensors/cpu-core-voltage"
  let body = @json.parse(
    (
      #|{"Id":"current","OperatingSpeedMHz":2850,"AverageFrequencyMHz":2675.5,"BandwidthPercent":62.5,
      #|"FrequencyRatio":1.2,"KernelPercent":15.5,"UserPercent":37.25,"ConsumedPowerWatt":125.25,
      #|"TemperatureCelsius":58.5,"ThrottlingCelsius":6.5,"CoreVoltage":{
      #|"Reading":0.925,"DataSourceUri":"/redfish/v1/Chassis/rack/Sensors/cpu-core-voltage"},
      #|"LocalMemoryBandwidthBytes":9007199254740993,"RemoteMemoryBandwidthBytes":null,
      #|"CorrectableCoreErrorCount":9223372036854775807,"UncorrectableCoreErrorCount":0,
      #|"CorrectableOtherErrorCount":2,"PowerLimitThrottleDuration":"PT2.5S",
      #|"ThermalLimitThrottleDuration":"PT0S","LifetimeStartDateTime":"2025-01-01T00:00:00Z","CoreMetrics":[]}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (
        processor,
        {
          "ProcessorType": "CPU",
          "MaxSpeedMHz": 3300,
          "Metrics": { "@odata.id": Json::string(metrics) },
        },
      ),
      (metrics, body),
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
  let cpu = client.get(processor).processor()
  guard cpu.metrics(client) is Value(got) else {
    fail("expected advertised metrics")
  }
  assert_eq(got.resource.uri, metrics)
  assert_eq(cpu.max_speed_mhz.value(), Some(3300.0))
  assert_eq(got.operating_speed_mhz.value(), Some(2850L))
  for
    pair in [
      (got.average_frequency_mhz, 2675.5),
      (got.bandwidth_percent, 62.5),
      (got.frequency_ratio, 1.2),
      (got.kernel_percent, 15.5),
      (got.user_percent, 37.25),
      (got.consumed_power_watts, 125.25),
      (got.temperature_celsius, 58.5),
      (got.throttling_headroom_celsius, 6.5),
    ] {
    let (reading, expected) = pair
    assert_eq(reading.value(), Some(expected))
  }
  assert_eq(got.local_memory_bandwidth_bytes.value(), Some(9007199254740993L))
  assert_true(got.remote_memory_bandwidth_bytes is Null)
  assert_eq(
    got.correctable_core_error_count.value(),
    Some(9223372036854775807L),
  )
  assert_eq(got.uncorrectable_core_error_count.value(), Some(0L))
  assert_eq(got.correctable_other_error_count.value(), Some(2L))
  assert_true(got.uncorrectable_other_error_count is Missing)
  assert_eq(got.power_limit_throttle_duration.value(), Some("PT2.5S"))
  assert_eq(got.thermal_limit_throttle_duration.value(), Some("PT0S"))
  assert_eq(got.lifetime_start_datetime.value(), Some("2025-01-01T00:00:00Z"))
  guard got.core_voltage_volts is Value(voltage) else {
    fail("expected core voltage")
  }
  assert_eq(voltage.reading.value(), Some(0.925))
  assert_eq(voltage.data_source_uri().value(), Some(source))
  assert_true(got.resource.json is { "CoreMetrics": Array([]), .. })
  assert_eq(client.get_processor_metrics(metrics).resource.uri, metrics)
  assert_eq(reads, [processor, metrics, metrics])
}

///|
async test "processor metrics preserve absent and null and do not invent modern readings" {
  let cpu = "/redfish/v1/Systems/node/Processors/cpu0"
  let metrics = cpu + "/Telemetry/current"
  let client = Client::from_inventory(Map([]))
  assert_true(parse_resource(cpu, {}).processor().metrics(client) is Missing)
  assert_true(
    parse_resource(cpu, { "Metrics": null }).processor().metrics(client) is Null,
  )
  let snapshot = parse_resource(cpu, {
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "current",
      "AverageFrequencyMHz": 1350.5,
      "ConsumedPowerWatt": null,
      "CorrectableCoreErrorCount": 0,
    },
  }).processor()
  guard snapshot.metrics(client) is Value(inline) else {
    fail("expected inline metrics")
  }
  assert_eq(inline.average_frequency_mhz.value(), Some(1350.5))
  assert_true(
    inline.operating_speed_mhz is Missing && inline.consumed_power_watts is Null,
  )
  assert_eq(inline.correctable_core_error_count.value(), Some(0L))
  try snapshot.metrics(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the consumed inline read to follow its link")
  }
}

///|
test "processor metrics reject malformed counters and measurement fields" {
  let path = "/redfish/v1/Systems/node/Processors/cpu0/Metrics"
  for
    raw in [
      "{\"OperatingSpeedMHz\":9223372036854775808}", "{\"CorrectableCoreErrorCount\":1.5}",
      "{\"BandwidthPercent\":\"42.5\"}", "{\"PowerLimitThrottleDuration\":1}",
    ] {
    try
      parse_resource(path, @json.parse(raw, preserve_number_repr=true)).processor_metrics()
    catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed processor data to fail")
    }
  }
}
