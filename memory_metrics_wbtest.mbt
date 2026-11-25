///|
async test "memory metrics distinguish current interval and lifetime counters on one module" {
  let dimm = "/redfish/v1/Systems/node/Memory/dimm0"
  let metrics = dimm + "/Telemetry/summary"
  let body = @json.parse(
    (
      #|{"Id":"summary","BandwidthPercent":36.5,"BlockSizeBytes":4096,"CapacityUtilizationPercent":25.5,
      #|"CorrectedPersistentErrorCount":0,"CorrectedVolatileErrorCount":9007199254740993,
      #|"DirtyShutdownCount":null,"OperatingSpeedMHz":4800,
      #|"CurrentPeriod":{"BlocksRead":17,"BlocksWritten":0,"CorrectableECCErrorCount":3,
      #|"UncorrectableECCErrorCount":0,"IndeterminateCorrectableErrorCount":null},
      #|"LifeTime":{"BlocksRead":9223372036854775807,"BlocksWritten":800,"CorrectableECCErrorCount":21,
      #|"UncorrectableECCErrorCount":1,"IndeterminateUncorrectableErrorCount":2},
      #|"LifetimeStartDateTime":"2025-01-01T00:00:00Z",
      #|"HealthData":{"DataLossDetected":false,"LastShutdownSuccess":true,"PerformanceDegraded":null,
      #|"PredictedMediaLifeLeftPercent":87.5,"RemainingSpareBlockPercentage":94,"AlarmTrips":{"Temperature":false}}}
    ),
    preserve_number_repr=true,
  )
  let snapshot = Client::from_inventory(
    Map([
      (
        dimm,
        { "Id": "dimm0", "Metrics": { "@odata.id": Json::string(metrics) } },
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
  let module_ = client.get(dimm).memory()
  guard module_.metrics(client) is Value(result) else {
    fail("expected module metrics")
  }
  assert_eq(result.resource.uri, metrics)
  assert_eq(result.bandwidth_percent.value(), Some(36.5))
  assert_eq(result.capacity_utilization_percent.value(), Some(25.5))
  assert_eq(result.block_size_bytes.value(), Some(4096L))
  assert_eq(result.operating_speed_reported.value(), Some(4800L))
  assert_eq(result.corrected_persistent_error_count.value(), Some(0L))
  assert_eq(
    result.corrected_volatile_error_count.value(),
    Some(9007199254740993L),
  )
  assert_true(result.dirty_shutdown_count is Null)
  assert_eq(
    result.lifetime_start_datetime.value(),
    Some("2025-01-01T00:00:00Z"),
  )
  guard result.current_period is Value(current) &&
    result.lifetime is Value(lifetime) &&
    result.health_data is Value(health) else {
    fail("expected reported metrics for both periods and health")
  }
  assert_eq(current.blocks_read.value(), Some(17L))
  assert_eq(current.blocks_written.value(), Some(0L))
  assert_eq(lifetime.blocks_read.value(), Some(9223372036854775807L))
  assert_eq(lifetime.blocks_written.value(), Some(800L))
  assert_eq(current.correctable_ecc_error_count.value(), Some(3L))
  assert_eq(lifetime.correctable_ecc_error_count.value(), Some(21L))
  assert_eq(current.uncorrectable_ecc_error_count.value(), Some(0L))
  assert_eq(lifetime.uncorrectable_ecc_error_count.value(), Some(1L))
  assert_true(current.indeterminate_correctable_error_count is Null)
  assert_true(current.indeterminate_uncorrectable_error_count is Missing)
  assert_eq(lifetime.indeterminate_uncorrectable_error_count.value(), Some(2L))
  assert_eq(health.data_loss_detected.value(), Some(false))
  assert_eq(health.last_shutdown_success.value(), Some(true))
  assert_true(health.performance_degraded is Null)
  assert_eq(health.predicted_media_life_left_percent.value(), Some(87.5))
  assert_eq(health.remaining_spare_block_percent.value(), Some(94.0))
  assert_true(
    result.resource.json
    is { "HealthData": { "AlarmTrips": Object(_), .. }, .. },
  )
  assert_eq(client.get_memory_metrics(metrics).resource.uri, metrics)
  assert_eq(reads, [dimm, metrics, metrics])
}

///|
async test "module metrics distinguish unreported intervals from explicit zero without guessing a link" {
  let dimm = "/redfish/v1/Systems/node/Memory/dimm0"
  let metrics = dimm + "/Telemetry/summary"
  let client = Client::from_inventory(Map([]))
  assert_true(parse_resource(dimm, {}).memory().metrics(client) is Missing)
  assert_true(
    parse_resource(dimm, { "Metrics": null }).memory().metrics(client) is Null,
  )
  let unit = parse_resource(dimm, {
    "Metrics": {
      "@odata.id": Json::string(metrics),
      "Id": "summary",
      "CurrentPeriod": { "CorrectableECCErrorCount": 0 },
      "LifeTime": null,
    },
  }).memory()
  guard unit.metrics(client) is Value(summary) &&
    summary.current_period is Value(current) else {
    fail("expected one inline observation")
  }
  assert_eq(current.correctable_ecc_error_count.value(), Some(0L))
  assert_true(summary.lifetime is Null && summary.health_data is Missing)
  try unit.metrics(client) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the next call to read the linked resource")
  }
}

///|
test "module metrics reject malformed shapes and non-integral counters" {
  let path = "/redfish/v1/Systems/node/Memory/dimm0/Metrics"
  for
    raw in [
      "{\"CurrentPeriod\":[]}", "{\"LifeTime\":{\"BlocksRead\":9223372036854775808}}",
      "{\"CorrectedVolatileErrorCount\":0.5}", "{\"HealthData\":{\"LastShutdownSuccess\":0}}",
    ] {
    let json = @json.parse(raw, preserve_number_repr=true)
    try parse_resource(path, json).memory_metrics() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed memory metrics to fail")
    }
  }
}
