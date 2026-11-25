///|
async test "drive and controller decode embedded SMART without extra reads" {
  let disk = "/redfish/v1/Chassis/rack/Drives/disk0"
  let control = "/redfish/v1/Systems/node/Storage/array/Controllers/A"
  let drive_metrics = disk + "/Telemetry"
  let controller_metrics = control + "/Telemetry"
  let payload = @json.parse(
    (
      #|{"Id":"summary","NVMeSMART":{
      #|"AvailableSparePercent":7.5,"AvailableSpareThresholdPercent":10,"PercentageUsed":112.5,
      #|"CompositeTemperatureCelsius":53.25,"PowerOnHours":500.5,
      #|"ControllerBusyTimeMinutes":11,"CriticalCompositeTempTimeMinutes":12,
      #|"WarningCompositeTempTimeMinutes":13,"PowerCycles":14,"UnsafeShutdowns":15,
      #|"DataUnitsRead":9007199254740993,"DataUnitsWritten":9223372036854775807,
      #|"HostReadCommands":17,"HostWriteCommands":18,
      #|"MediaAndDataIntegrityErrors":0,"NumberOfErrorInformationLogEntries":null,
      #|"ThermalMgmtTemp1TotalTimeSeconds":19,"ThermalMgmtTemp1TransitionCount":20,
      #|"ThermalMgmtTemp2TotalTimeSeconds":21,"ThermalMgmtTemp2TransitionCount":22,
      #|"TemperatureSensorsCelsius":[55.25,null,0],"CriticalWarnings":{
      #|"MediaInReadOnly":false,"OverallSubsystemDegraded":true,"PowerBackupFailed":false,
      #|"SpareCapacityWornOut":true},"EGCriticalWarningSummary":{"NamespacesInReadOnlyMode":true,
      #|"ReliabilityDegraded":false,"SpareCapacityUnderThreshold":true}}}
    ),
    preserve_number_repr=true,
  )
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let snapshot = Client::from_inventory(
    Map([
      (disk, { "Metrics": link(drive_metrics) }),
      (control, { "Metrics": link(controller_metrics) }),
      (drive_metrics, payload),
      (controller_metrics, payload),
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
  guard client.get(disk).drive().metrics(client) is Value(drive) &&
    client.get(control).storage_controller().metrics(client)
    is Value(controller) &&
    drive.nvme_smart() is Value(drive_smart) &&
    controller.nvme_smart() is Value(controller_smart) else {
    fail("expected distinct advertised reads with embedded SMART")
  }
  for stats in [drive_smart, controller_smart] {
    for
      pair in [
        (stats.available_spare_percent, 7.5),
        (stats.available_spare_threshold_percent, 10.0),
        (stats.percentage_used, 112.5),
        (stats.composite_temperature_celsius, 53.25),
        (stats.power_on_hours, 500.5),
      ] {
      let (field, expected) = pair
      assert_eq(field.value(), Some(expected))
    }
    for
      pair in [
        (stats.controller_busy_time_minutes, 11L),
        (stats.critical_composite_temperature_minutes, 12L),
        (stats.warning_composite_temperature_minutes, 13L),
        (stats.power_cycles, 14L),
        (stats.unsafe_shutdowns, 15L),
        (stats.data_units_read, 9007199254740993L),
        (stats.data_units_written, 9223372036854775807L),
        (stats.host_read_commands, 17L),
        (stats.host_write_commands, 18L),
        (stats.media_and_data_integrity_errors, 0L),
        (stats.thermal_management_temp1_time_seconds, 19L),
        (stats.thermal_management_temp1_transitions, 20L),
        (stats.thermal_management_temp2_time_seconds, 21L),
        (stats.thermal_management_temp2_transitions, 22L),
      ] {
      let (field, expected) = pair
      assert_eq(field.value(), Some(expected))
    }
    assert_true(stats.error_information_log_entries is Null)
    guard stats.temperature_sensors_celsius is Value([first, missing, third]) &&
      stats.critical_warnings is Value(warnings) &&
      stats.endurance_group_warnings is Value(group) else {
      fail("expected ordered temperatures and separate warning groups")
    }
    assert_eq(first.value(), Some(55.25))
    assert_true(missing is Null)
    assert_eq(third.value(), Some(0.0))
    assert_eq(warnings.media_read_only.value(), Some(false))
    assert_eq(warnings.subsystem_degraded.value(), Some(true))
    assert_eq(warnings.power_backup_failed.value(), Some(false))
    assert_eq(warnings.spare_capacity_worn_out.value(), Some(true))
    assert_true(warnings.pmr_unreliable is Missing)
    assert_eq(group.namespaces_read_only.value(), Some(true))
    assert_eq(group.reliability_degraded.value(), Some(false))
    assert_eq(group.spare_capacity_under_threshold.value(), Some(true))
  }
  assert_eq(reads, [disk, drive_metrics, control, controller_metrics])
}

///|
test "omitted, null, and empty SMART sections do not imply zero data or flags" {
  let uri = "/redfish/v1/Chassis/rack/Drives/disk0/Metrics"
  assert_true(parse_resource(uri, {}).drive_metrics().nvme_smart() is Missing)
  let null_body = parse_resource(uri, { "NVMeSMART": null })
  assert_true(null_body.storage_controller_metrics().nvme_smart() is Null)
  let empty_body = parse_resource(uri, {
    "NVMeSMART": {
      "TemperatureSensorsCelsius": [],
      "CriticalWarnings": { "PMRUnreliable": null },
      "EGCriticalWarningSummary": null,
    },
  })
  guard empty_body.drive_metrics().nvme_smart() is Value(stats) &&
    stats.critical_warnings is Value(warnings) else {
    fail("expected explicit sections")
  }
  assert_true(stats.temperature_sensors_celsius is Value([]))
  assert_true(stats.power_cycles is Missing)
  assert_true(warnings.pmr_unreliable is Null)
  assert_true(warnings.media_read_only is Missing)
  assert_true(stats.endurance_group_warnings is Null)
}

///|
test "invalid SMART fields fail lazily without discarding generic storage counters" {
  let uri = "/redfish/v1/Chassis/rack/Drives/disk0/Metrics"
  for
    body in [
      "{\"NVMeSMART\": []}", "{\"NVMeSMART\": {\"DataUnitsRead\":9223372036854775808}}",
      "{\"NVMeSMART\": {\"TemperatureSensorsCelsius\":[false]}}", "{\"NVMeSMART\": {\"CriticalWarnings\":{\"PMRUnreliable\":1}}}",
    ] {
    let resource = parse_resource(
      uri,
      @json.parse(body, preserve_number_repr=true),
    )
    let drive = resource.drive_metrics()
    let controller = resource.storage_controller_metrics()
    assert_true(drive.bad_block_count is Missing)
    assert_true(controller.state_change_count is Missing)
    try drive.nvme_smart() catch {
      InvalidResponse(_) => ()
      error => raise error
    } noraise {
      _ => fail("expected malformed SMART data to fail")
    }
  }
}
