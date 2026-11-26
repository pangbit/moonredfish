///|
fn chassis_sensor_fixture(
  requests : Array[String],
  exhaust_missing~ : Bool = false,
) -> Client raise RedfishError {
  let chassis = "/redfish/v1/Chassis/rack-4"
  let page = chassis + "/Sensors"
  let link = (uri : String) => ({ "@odata.id": @json.to_json(uri) } : Json)
  let body : Json = {
    "Id": "rack-4",
    "Status": { "State": "Enabled", "Health": "OK", "HealthRollup": "Warning" },
    "Sensors": link(page),
    "Thermal": link(chassis + "/Thermal"),
    "Power": link(chassis + "/Power"),
  }
  let sensors : Array[Json] = [
    {
      "Id": "inlet",
      "ReadingType": "Temperature",
      "ReadingUnits": "Cel",
      "Reading": 23.5,
      "Status": { "Health": "OK" },
    },
    {
      "Id": "exhaust",
      "ReadingType": "Temperature",
      "ReadingUnits": "Cel",
      "Reading": 31,
      "Status": { "Health": "OK" },
    },
    {
      "Id": "fan",
      "ReadingType": "Rotational",
      "ReadingUnits": "{rev}/min",
      "Reading": 0,
      "Status": { "Health": "Warning" },
    },
    {
      "Id": "power",
      "ReadingType": "Power",
      "ReadingUnits": "W",
      "Reading": 182.75,
      "Status": { "Health": "OK" },
    },
    {
      "Id": "outlet",
      "ReadingType": "Temperature",
      "ReadingUnits": "Cel",
      "Reading": null,
      "Status": { "State": "UnavailableOffline" },
    },
    { "Id": "board", "ReadingType": "Temperature", "ReadingUnits": "Cel" },
  ]
  let root : Json = { "Chassis": link("/redfish/v1/Chassis") }
  let owners : Json = { "Members": [link(chassis)] }
  let replies = Map([
    ("/redfish/v1/", (200, root.stringify())),
    ("/redfish/v1/Chassis", (200, owners.stringify())),
    (chassis, (200, body.stringify())),
  ])
  let members = []
  for sensor in sensors {
    guard sensor is { "Id": String(id), .. } else {
      raise InvalidResponse("missing fixture ID")
    }
    let uri = page + "/" + id
    members.push(link(uri))
    replies[uri] = if id == "exhaust" && exhaust_missing {
      (404, "{}")
    } else {
      (200, sensor.stringify())
    }
  }
  let collection : Json = { "Members": @json.to_json(members) }
  replies[page] = (200, collection.stringify())
  drive_volume_fixture(replies, requests)
}

///|
async test "strict chassis sensor navigation stops at an unreadable sensor" {
  let requests = []
  let client = chassis_sensor_fixture(requests, exhaust_missing=true)
  guard client.chassis() is [owner] else {
    fail("expected one advertised chassis")
  }
  let page = owner.uri + "/Sensors"
  assert_eq(requests, ["/redfish/v1/", "/redfish/v1/Chassis", owner.uri])
  requests.clear()
  try client.sensors(owner) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected strict navigation to stop")
  }
  assert_eq(requests, [page, page + "/inlet", page + "/exhaust"])
}

///|
async test "chassis environment preserves units, sensor health, and missing readings after a 404" {
  let owner = "/redfish/v1/Chassis/rack-4"
  let page = owner + "/Sensors"
  let ids = ["inlet", "exhaust", "fan", "power", "outlet", "board"]
  for exhaust_missing in [false, true] {
    let requests = []
    let client = chassis_sensor_fixture(requests, exhaust_missing~)
    guard client.chassis() is [resource] else { fail("expected a chassis") }
    let chassis = resource.chassis_info()
    guard chassis.status is Value(status) else {
      fail("missing chassis status")
    }
    assert_eq(status.health.value(), Some("OK"))
    assert_eq(status.health_rollup.value(), Some("Warning"))
    let result = chassis.sensors(client)
    guard result.items is Value(items) else {
      fail("expected readable sensors")
    }
    let readable = ids.filter(id => !exhaust_missing || id != "exhaust")
    assert_eq(
      items.map(s => s.resource.uri),
      readable.map(id => page + "/" + id),
    )
    let temperatures = items.filter(s => s.reading_type is Value("Temperature"))
    assert_eq(
      temperatures.map(s => s.resource.id),
      readable.filter(id => id != "fan" && id != "power").map(id => Some(id)),
    )
    assert_true(temperatures.iter().all(s => s.reading_units is Value("Cel")))
    for sensor in items {
      match sensor.resource.id {
        Some("inlet") | Some("exhaust") => {
          let expected = if sensor.resource.id == Some("inlet") {
            23.5
          } else {
            31.0
          }
          assert_eq(sensor.reading.value(), Some(expected))
          assert_true(sensor.status is Value({ health: Value("OK"), .. }))
        }
        Some("fan") => {
          assert_true(sensor.reading_type is Value("Rotational"))
          assert_true(sensor.reading_units is Value("{rev}/min"))
          assert_true(sensor.reading is Value(0.0))
          assert_true(sensor.status is Value({ health: Value("Warning"), .. }))
        }
        Some("power") => {
          assert_true(sensor.reading_type is Value("Power"))
          assert_true(sensor.reading_units is Value("W"))
          assert_true(sensor.reading is Value(182.75))
          assert_true(sensor.status is Value({ health: Value("OK"), .. }))
        }
        Some("outlet") => {
          assert_true(sensor.reading is Null)
          assert_true(
            sensor.status
            is Value(
              { state: Value("UnavailableOffline"), health: Missing, .. }
            ),
          )
        }
        Some("board") => {
          assert_true(sensor.reading is Missing)
          assert_true(sensor.status is Missing)
        }
        _ => fail("unexpected fixture sensor")
      }
    }
    if exhaust_missing {
      assert_eq(result.failures.length(), 1)
      assert_true(
        result.failures.get(page + "/exhaust") is Some(HttpStatus(404)),
      )
    } else {
      assert_true(result.failures.is_empty())
    }
    assert_eq(
      requests,
      ["/redfish/v1/", "/redfish/v1/Chassis", owner, page] +
      ids.map(id => page + "/" + id),
    )
  }
}

///|
test "saved sensor thresholds preserve the group, entry and reading separately" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let missing = parse_resource(uri, {
    "ReadingRangeMin": 0, "MinAllowableOperatingValue": 5, "PeakReading": 35,
  }).sensor()
  assert_true(missing.thresholds() is Missing)
  assert_true(parse_resource(uri, { "Thresholds": null }).sensor().thresholds() is Null)
  let empty = parse_resource(uri, { "Thresholds": {} }).sensor()
  guard empty.thresholds() is Value(group) else { fail("expected a reported threshold group") }
  assert_true(group.lower_fatal is Missing && group.upper_critical_user is Missing)

  let sensor = parse_resource(uri, {
    "Thresholds": {
      "LowerCaution": null, "LowerCritical": {}, "LowerFatal": { "Reading": 0 },
      "UpperCritical": { "Reading": null }, "UpperCriticalUser": { "Reading": 65.5 },
      "UpperCautionUser": { "HysteresisReading": 2 },
    },
  }).sensor()
  guard sensor.thresholds() is Value(t) else { fail("expected saved thresholds") }
  assert_true(t.lower_caution is Null && t.lower_caution_user is Missing)
  assert_true(t.lower_critical is Value({ reading: Missing, .. }))
  assert_true(t.lower_fatal is Value({ reading: Value(0.0), .. }))
  assert_true(t.upper_critical is Value({ reading: Null, .. }))
  assert_true(t.upper_critical_user is Value({ reading: Value(65.5), .. }))
  assert_true(t.upper_caution_user is Value({ reading: Missing, .. }) && t.upper_caution is Missing)
}

///|
test "saved threshold metadata stays attached to its own reading" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let sensor = parse_resource(uri, {
    "Thresholds": {
      "UpperCritical": {
        "Reading": 70, "Activation": "Disabled", "DwellTime": "PT1.250S",
        "HysteresisDuration": "PT2.500S", "HysteresisReading": -1.75,
      },
      "UpperCriticalUser": {
        "Activation": "FutureDirection", "DwellTime": null, "HysteresisReading": 0,
      },
      "LowerCaution": { "Activation": null, "HysteresisDuration": "PT0S" },
      "LowerFatal": { "Reading": 0, "HysteresisDuration": null, "HysteresisReading": null },
    },
  }).sensor()
  guard sensor.thresholds() is Value(group) &&
    group.upper_critical is Value(critical) && group.upper_critical_user is Value(user) &&
    group.lower_caution is Value(caution) && group.lower_fatal is Value(fatal) else {
    fail("expected four reported threshold entries")
  }
  assert_true(critical.reading is Value(70.0) && critical.activation is Value("Disabled"))
  assert_true(critical.dwell_time is Value("PT1.250S") && critical.hysteresis_duration is Value("PT2.500S"))
  assert_true(critical.hysteresis_reading is Value(-1.75))
  assert_true(user.reading is Missing && user.activation is Value("FutureDirection"))
  assert_true(user.dwell_time is Null && user.hysteresis_duration is Missing && user.hysteresis_reading is Value(0.0))
  assert_true(caution.activation is Null && caution.hysteresis_duration is Value("PT0S"))
  assert_true(caution.dwell_time is Missing && caution.hysteresis_reading is Missing)
  assert_true(fatal.activation is Missing && fatal.hysteresis_duration is Null && fatal.hysteresis_reading is Null)
}

///|
test "equipment operating limits retain each reported endpoint independently" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let sensor = parse_resource(uri, {
    "ReadingRangeMin": -40, "ReadingRangeMax": 85,
    "LowestReading": 12, "PeakReading": 35,
    "Thresholds": { "LowerCritical": { "Reading": 5 }, "UpperCritical": { "Reading": 70 } },
  }).sensor()
  assert_true(sensor.min_allowable_operating_value() is Missing)
  assert_true(sensor.max_allowable_operating_value() is Missing)
  assert_true(sensor.adjusted_min_allowable_operating_value() is Missing)
  assert_true(sensor.adjusted_max_allowable_operating_value() is Missing)

  let partial = parse_resource(uri, {
    "MinAllowableOperatingValue": 0, "MaxAllowableOperatingValue": null,
    "AdjustedMaxAllowableOperatingValue": 72.5,
  }).sensor()
  assert_true(partial.min_allowable_operating_value() is Value(0.0))
  assert_true(partial.max_allowable_operating_value() is Null)
  assert_true(partial.adjusted_min_allowable_operating_value() is Missing)
  assert_true(partial.adjusted_max_allowable_operating_value() is Value(72.5))

  let adjusted = parse_resource(uri, {
    "MinAllowableOperatingValue": null,
    "AdjustedMinAllowableOperatingValue": -1.25, "AdjustedMaxAllowableOperatingValue": null,
  }).sensor()
  assert_true(adjusted.min_allowable_operating_value() is Null)
  assert_true(adjusted.max_allowable_operating_value() is Missing)
  assert_true(adjusted.adjusted_min_allowable_operating_value() is Value(-1.25))
  assert_true(adjusted.adjusted_max_allowable_operating_value() is Null)
}

///|
test "saved calibration offset and timestamp stay independent of the reported reading" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let signed = parse_resource(uri, {
    "Reading": 23.5, "Calibration": -0.75, "CalibrationTime": "2024-05-17T09:08:07.0040-03:30",
  }).sensor()
  assert_true(signed.reading is Value(23.5) && signed.calibration_offset() is Value(-0.75))
  assert_true(signed.calibration_time() is Value("2024-05-17T09:08:07.0040-03:30"))

  let positive = parse_resource(uri, { "Calibration": 1.25 }).sensor()
  assert_true(positive.calibration_offset() is Value(1.25) && positive.reading is Missing)
  assert_true(positive.calibration_time() is Missing)
  let zero = parse_resource(uri, { "Reading": 23.5, "Calibration": 0, "CalibrationTime": null }).sensor()
  assert_true(zero.reading is Value(23.5) && zero.calibration_offset() is Value(0.0))
  assert_true(zero.calibration_time() is Null)

  let time_only = parse_resource(uri, { "CalibrationTime": "2024-05-17T18:40:00+05:45" }).sensor()
  assert_true(time_only.calibration_offset() is Missing)
  assert_true(time_only.calibration_time() is Value("2024-05-17T18:40:00+05:45"))
  let unavailable = parse_resource(uri, {
    "Reading": 23.5, "ReadingTime": "2024-06-03T12:00:00Z", "Calibration": null,
  }).sensor()
  assert_true(unavailable.reading is Value(23.5) && unavailable.calibration_offset() is Null)
  assert_true(unavailable.calibration_time() is Missing)
}

///|
test "sensor acquisition time and range use only their reported properties" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let historical = parse_resource(uri, {
    "Reading": 23.5,
    "LowestReading": 12,
    "PeakReading": 35,
    "PeakReadingTime": "2024-06-03T12:00:00Z",
    "Thresholds": { "UpperCritical": { "Reading": 70 } },
  }).sensor()
  assert_true(historical.reading_time() is Missing)
  assert_true(historical.reading_range_min() is Missing)
  assert_true(historical.reading_range_max() is Missing)
  let partial = parse_resource(uri, {
    "ReadingRangeMax": null,
    "ReadingRangeMin": 0,
    "ReadingTime": "2024-06-03T18:01:02.1200+05:45",
  }).sensor()
  assert_true(partial.reading_time() is Value("2024-06-03T18:01:02.1200+05:45"))
  assert_true(partial.reading_range_min() is Value(0.0))
  assert_true(partial.reading_range_max() is Null)
  let upper = parse_resource(uri, {
    "ReadingRangeMin": null, "ReadingRangeMax": 85.75, "ReadingTime": null,
  }).sensor()
  assert_true(upper.reading_time() is Null)
  assert_true(upper.reading_range_min() is Null)
  assert_true(upper.reading_range_max() is Value(85.75))
}

///|
test "sensor accuracy, significant digits and basis retain their own reported values" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let legacy = parse_resource(uri, {
    "Accuracy": 4.5, "Reading": 23.5, "Thresholds": { "UpperCritical": { "Reading": 70 } },
  }).sensor()
  assert_true(legacy.reading_accuracy() is Missing)
  assert_true(legacy.precision() is Missing)
  assert_true(legacy.reading_basis() is Missing)

  let zero = parse_resource(uri, {
    "ReadingAccuracy": 0, "Precision": null, "ReadingBasis": "Zero",
  }).sensor()
  assert_true(zero.reading_accuracy() is Value(0.0))
  assert_true(zero.precision() is Null)
  assert_true(zero.reading_basis() is Value("Zero"))

  let partial = parse_resource(uri, {
    "Accuracy": 4.5, "ReadingAccuracy": null, "Precision": 3, "ReadingBasis": null,
  }).sensor()
  assert_true(partial.reading_accuracy() is Null)
  assert_true(partial.precision() is Value(3.0))
  assert_true(partial.reading_basis() is Null)
  let future = parse_resource(uri, { "ReadingBasis": "FutureBasis" }).sensor()
  assert_true(future.reading_basis() is Value("FutureBasis"))
}

///|
test "sensor averaging keeps the reported value, duration and completion independent" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let absent = parse_resource(uri, {
    "Reading": 23.5, "LowestReading": 12, "PeakReading": 35,
  }).sensor()
  assert_true(absent.average_reading() is Missing)
  assert_true(absent.averaging_interval() is Missing)
  assert_true(absent.averaging_interval_achieved() is Missing)

  let incomplete = parse_resource(uri, {
    "Reading": 23.5, "AverageReading": 0,
    "AveragingInterval": "PT1M30.500S", "AveragingIntervalAchieved": false,
  }).sensor()
  assert_true(incomplete.reading is Value(23.5))
  assert_true(incomplete.average_reading() is Value(0.0))
  assert_true(incomplete.averaging_interval() is Value("PT1M30.500S"))
  assert_true(incomplete.averaging_interval_achieved() is Value(false))

  let unknown = parse_resource(uri, {
    "AverageReading": null, "AveragingInterval": null, "AveragingIntervalAchieved": null,
  }).sensor()
  assert_true(unknown.average_reading() is Null)
  assert_true(unknown.averaging_interval() is Null)
  assert_true(unknown.averaging_interval_achieved() is Null)
}

///|
test "sensor historical extrema and their timestamps are independently reported" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let other = parse_resource(uri, {
    "Reading": 23.5, "ReadingTime": "2024-06-03T18:01:02.1200+05:45",
    "ReadingRangeMin": -40.5, "ReadingRangeMax": 85.75,
    "LowestIntervalReading": 19.25, "PeakIntervalReading": 25.75,
  }).sensor()
  assert_true(other.peak_reading() is Missing && other.lowest_reading() is Missing)
  assert_true(other.peak_reading_time() is Missing && other.lowest_reading_time() is Missing)

  let partial = parse_resource(uri, {
    "PeakReading": null, "PeakReadingTime": "2024-06-03T12:00:00.0100Z",
    "LowestReading": 0, "LowestReadingTime": null,
  }).sensor()
  assert_true(partial.peak_reading() is Null)
  assert_true(partial.peak_reading_time() is Value("2024-06-03T12:00:00.0100Z"))
  assert_true(partial.lowest_reading() is Value(0.0))
  assert_true(partial.lowest_reading_time() is Null)

  let sparse = parse_resource(uri, {
    "PeakReading": 32.75, "LowestReadingTime": "2024-06-03T06:01:02.0500-03:30",
  }).sensor()
  assert_true(sparse.peak_reading() is Value(32.75) && sparse.peak_reading_time() is Missing)
  assert_true(sparse.lowest_reading() is Missing)
  assert_true(sparse.lowest_reading_time() is Value("2024-06-03T06:01:02.0500-03:30"))
}

///|
test "sensor interval extrema and last reset time use only their own fields" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let history = parse_resource(uri, {
    "Reading": 23.5, "AverageReading": 21.75, "AveragingInterval": "PT1M30S",
    "LowestReading": 12, "LowestReadingTime": "2024-06-03T09:31:02Z",
    "PeakReading": 35, "PeakReadingTime": "2024-06-03T12:00:00Z",
  }).sensor()
  assert_true(history.lowest_interval_reading() is Missing)
  assert_true(history.peak_interval_reading() is Missing)
  assert_true(history.sensor_reset_time() is Missing)

  let partial = parse_resource(uri, {
    "LowestIntervalReading": 0, "PeakIntervalReading": null, "SensorResetTime": null,
  }).sensor()
  assert_true(partial.lowest_interval_reading() is Value(0.0))
  assert_true(partial.peak_interval_reading() is Null)
  assert_true(partial.sensor_reset_time() is Null)

  let upper = parse_resource(uri, {
    "LowestIntervalReading": null, "PeakIntervalReading": 25.75,
    "SensorResetTime": "2024-06-02T22:10:11.0400-03:30",
  }).sensor()
  assert_true(upper.lowest_interval_reading() is Null)
  assert_true(upper.peak_interval_reading() is Value(25.75))
  assert_true(upper.sensor_reset_time() is Value("2024-06-02T22:10:11.0400-03:30"))
}

///|
test "sensor lifetime accumulation and start time are reported independently" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/metered-energy"
  let period = parse_resource(uri, {
    "Reading": 12.5, "AverageReading": 10, "AveragingInterval": "PT5M",
    "SensorResetTime": "2024-06-01T08:30:00Z",
  }).sensor()
  assert_true(period.lifetime_reading() is Missing)
  assert_true(period.lifetime_start_datetime() is Missing)

  let zero = parse_resource(uri, {
    "LifetimeReading": 0, "LifetimeStartDateTime": null,
  }).sensor()
  assert_true(zero.lifetime_reading() is Value(0.0))
  assert_true(zero.lifetime_start_datetime() is Null)
  let start = parse_resource(uri, {
    "LifetimeReading": null, "LifetimeStartDateTime": "2023-01-17T06:07:08.0120-03:30",
  }).sensor()
  assert_true(start.lifetime_reading() is Null)
  assert_true(start.lifetime_start_datetime() is Value("2023-01-17T06:07:08.0120-03:30"))
}

///|
test "power sensor preserves each reported AC quantity independently" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/input-power"
  let partial = parse_resource(uri, {
    "ReadingType": "Power", "ReadingUnits": "W", "Reading": 80.4,
    "ApparentVA": 100.5, "ReactiveVAR": 60.3,
  }).sensor()
  assert_true(partial.reading is Value(80.4))
  assert_true(partial.apparent_va() is Value(100.5))
  assert_true(partial.reactive_var() is Value(60.3))
  assert_true(partial.power_factor() is Missing)

  let zero = parse_resource(uri, {
    "ReadingType": "Power", "Reading": 0, "ReactiveVAR": 0, "PowerFactor": null,
  }).sensor()
  assert_true(zero.apparent_va() is Missing)
  assert_true(zero.reactive_var() is Value(0.0))
  assert_true(zero.power_factor() is Null)
  let signed = parse_resource(uri, {
    "ReadingType": "Power", "Reading": -80.4, "ApparentVA": null, "PowerFactor": -0.8,
  }).sensor()
  assert_true(signed.apparent_va() is Null)
  assert_true(signed.reactive_var() is Missing)
  assert_true(signed.power_factor() is Value(-0.8))
}

///|
test "energy sensor preserves separate active, apparent and reactive energy" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/metered-energy"
  let partial = parse_resource(uri, {
    "ReadingType": "EnergykWh", "ReadingUnits": "kW.h", "Reading": 12.5,
    "LifetimeReading": 4832.75, "ReactivekVARh": -9.375,
  }).sensor()
  assert_true(partial.reading is Value(12.5))
  assert_true(partial.apparent_kvah() is Missing)
  assert_true(partial.reactive_kvarh() is Value(-9.375))

  let zero = parse_resource(uri, {
    "ReadingType": "EnergykWh", "ApparentkVAh": 0, "ReactivekVARh": null,
  }).sensor()
  assert_true(zero.apparent_kvah() is Value(0.0))
  assert_true(zero.reactive_kvarh() is Null)
  let unreported = parse_resource(uri, {
    "ReadingType": "EnergykWh", "Reading": 12.5, "ApparentkVAh": null,
  }).sensor()
  assert_true(unreported.apparent_kvah() is Null)
  assert_true(unreported.reactive_kvarh() is Missing)
}

///|
test "sensor waveform fields preserve the reported scale, angle and availability" {
  let current = "/redfish/v1/Chassis/rack/Sensors/input-current"
  let sparse = parse_resource(current, {
    "ReadingType": "Current", "Reading": 4, "PeakReading": 6,
  }).sensor()
  assert_true(sparse.thd_percent() is Missing && sparse.crest_factor() is Missing)
  let reported = parse_resource(current, {
    "ReadingType": "Current", "THDPercent": 0, "CrestFactor": null,
  }).sensor()
  assert_true(reported.thd_percent() is Value(0.0) && reported.crest_factor() is Null)
  let voltage = parse_resource("/redfish/v1/Chassis/rack/Sensors/input-voltage", {
    "ReadingType": "Voltage", "THDPercent": null, "CrestFactor": 1.65,
  }).sensor()
  assert_true(voltage.thd_percent() is Null && voltage.crest_factor() is Value(1.65))

  let uri = "/redfish/v1/Chassis/rack/Sensors/input-power"
  let power = parse_resource(uri, { "ReadingType": "Power", "PowerFactor": 0.8 }).sensor()
  assert_true(power.phase_angle_degrees() is Missing)
  let lag = parse_resource(uri, { "ReadingType": "Power", "PhaseAngleDegrees": -36.875 }).sensor()
  assert_true(lag.phase_angle_degrees() is Value(-36.875))
  let zero = parse_resource(uri, { "ReadingType": "Power", "PhaseAngleDegrees": 0 }).sensor()
  assert_true(zero.phase_angle_degrees() is Value(0.0))
  let unknown = parse_resource(uri, { "ReadingType": "Power", "PhaseAngleDegrees": null }).sensor()
  assert_true(unknown.phase_angle_degrees() is Null)
}

///|
test "sensor conductor combination and monitored voltage type are independent" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/input-current"
  let future = parse_resource(uri, {
    "ElectricalContext": "FutureConductorGroup", "VoltageType": "FutureVoltageKind",
  }).sensor()
  assert_true(future.electrical_context() is Value("FutureConductorGroup"))
  assert_true(future.voltage_type() is Value("FutureVoltageKind"))

  let context_only = parse_resource(uri, { "ElectricalContext": "Neutral" }).sensor()
  assert_true(context_only.electrical_context() is Value("Neutral"))
  assert_true(context_only.voltage_type() is Missing)
  let voltage_only = parse_resource(uri, { "VoltageType": "DC" }).sensor()
  assert_true(voltage_only.electrical_context() is Missing)
  assert_true(voltage_only.voltage_type() is Value("DC"))

  let empty = parse_resource(uri, {
    "ElectricalContext": null, "VoltageType": null, "ReadingType": "Voltage",
  }).sensor()
  assert_true(empty.electrical_context() is Null && empty.voltage_type() is Null)
}

///|
test "sensor retains reported power load, legacy percent error and related item count" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/input-power"
  let power = parse_resource(uri, {
    "ReadingType": "Power", "ReadingUnits": "W", "Reading": 80.4,
    "LoadPercent": 32.5, "Accuracy": 1.75, "ReadingAccuracy": 0.4,
    "RelatedItem@odata.count": 3, "RelatedItem": [{ "@odata.id": "/redfish/v1/Chassis/rack" }],
  }).sensor()
  assert_true(power.load_percent() is Value(32.5) && power.reading is Value(80.4))
  assert_true(power.legacy_accuracy_percent() is Value(1.75) && power.reading_accuracy() is Value(0.4))
  assert_true(power.related_item_count() is Value(3L))

  let zero = parse_resource(uri, {
    "ReadingType": "Power", "LoadPercent": 0, "Accuracy": 0, "RelatedItem@odata.count": 0,
  }).sensor()
  assert_true(zero.load_percent() is Value(0.0) && zero.reading is Missing)
  assert_true(zero.legacy_accuracy_percent() is Value(0.0) && zero.reading_accuracy() is Missing)
  assert_true(zero.related_item_count() is Value(0L))

  let missing = parse_resource(uri, {
    "ReadingType": "Percent", "Reading": 60, "ReadingAccuracy": 0.25, "RelatedItem": [],
  }).sensor()
  assert_true(missing.load_percent() is Missing && missing.legacy_accuracy_percent() is Missing)
  assert_true(missing.related_item_count() is Missing)
  let unknown = parse_resource(uri, {
    "ReadingType": "Power", "LoadPercent": null, "Accuracy": null,
    "RelatedItem@odata.count": null, "RelatedItem": [],
  }).sensor()
  assert_true(unknown.load_percent() is Null && unknown.legacy_accuracy_percent() is Null)
  assert_true(unknown.related_item_count() is Null)
}

///|
test "sensor group, enablement and RPM retain their reported fields" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/fan-bank"
  let declared = parse_resource(uri, {
    "Implementation": "Synthesized", "Reading": 37.5, "ReadingUnits": "%",
    "Enabled": true, "SpeedRPM": 1425.5, "Status": { "Health": "OK" },
    "SensorGroup": {
      "GroupName": "Fan inputs", "Status": { "Health": "Warning" },
      "RedundancyGroup": [{ "@odata.id": "/redfish/v1/Sensors/b" }, { "@odata.id": "/redfish/v1/Sensors/a" }],
    },
  }).sensor()
  guard declared.sensor_group() is Value(group) else { fail("missing group") }
  assert_true(group.group_name is Value("Fan inputs"))
  assert_true(group.member_links is Value(["/redfish/v1/Sensors/b", "/redfish/v1/Sensors/a"]))
  assert_true(group.status is Value({ health: Value("Warning"), .. }))
  assert_true(declared.status is Value({ health: Value("OK"), .. }))
  assert_true(declared.enabled() is Value(true) && declared.speed_rpm() is Value(1425.5))
  assert_true(declared.reading is Value(37.5))

  let stopped = parse_resource(uri, { "Enabled": false, "SpeedRPM": 0 }).sensor()
  assert_true(stopped.enabled() is Value(false) && stopped.speed_rpm() is Value(0.0))
  assert_true(stopped.reading is Missing && stopped.sensor_group() is Missing)
  let sparse = parse_resource(uri, { "Reading": 0, "Status": { "Health": "OK" } }).sensor()
  assert_true(sparse.enabled() is Missing && sparse.speed_rpm() is Missing)
  let unknown = parse_resource(uri, { "Enabled": null, "SpeedRPM": null, "SensorGroup": null }).sensor()
  assert_true(unknown.enabled() is Null && unknown.speed_rpm() is Null && unknown.sensor_group() is Null)
  let empty = parse_resource(uri, { "Implementation": "Synthesized", "SensorGroup": {} }).sensor()
  assert_true(empty.sensor_group() is Value({ member_links: Missing, group_name: Missing, status: Missing }))
  let no_members = parse_resource(uri, { "Implementation": "Synthesized", "SensorGroup": { "RedundancyGroup": [] } }).sensor()
  assert_true(no_members.sensor_group() is Value({ member_links: Value([]), .. }))
}

///|
test "sensor identifiers retain their own text and availability" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/input-current"
  let sparse = parse_resource(uri, {
    "Id": "input-current", "Name": "Assignable current probe", "UserLabel": "Feed B",
    "Manufacturer": "", "Model": null, "PartNumber": "00042-P", "SerialNumber": "000007-DEMO",
  }).sensor()
  assert_true(sparse.manufacturer() is Value("") && sparse.model() is Null)
  assert_true(sparse.part_number() is Value("00042-P") && sparse.spare_part_number() is Missing)
  assert_true(sparse.sku() is Missing && sparse.serial_number() is Value("000007-DEMO"))

  let alternate = parse_resource(uri, {
    "Name": "Assignable current probe", "SparePartNumber": "00042-S", "SKU": "", "SerialNumber": null,
  }).sensor()
  assert_true(alternate.manufacturer() is Missing && alternate.model() is Missing)
  assert_true(alternate.part_number() is Missing && alternate.spare_part_number() is Value("00042-S"))
  assert_true(alternate.sku() is Value("") && alternate.serial_number() is Null)
}

///|
test "sensor physical context and user label retain each saved field" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/input-current"
  let reported = parse_resource(uri, {
    "Name": "Assignable current probe", "ElectricalContext": "Line2ToNeutral",
    "PhysicalContext": "FutureRegion", "PhysicalSubContext": "FutureUsage", "UserLabel": "",
  }).sensor()
  assert_true(reported.physical_context() is Value("FutureRegion"))
  assert_true(reported.physical_sub_context() is Value("FutureUsage"))
  assert_true(reported.user_label() is Value(""))

  let sparse = parse_resource(uri, {
    "Name": "Assignable current probe", "ElectricalContext": "Line2ToNeutral",
    "PhysicalSubContext": null,
  }).sensor()
  assert_true(sparse.physical_context() is Missing)
  assert_true(sparse.physical_sub_context() is Null)
  assert_true(sparse.user_label() is Missing)
  let other = parse_resource(uri, { "PhysicalContext": null, "UserLabel": null }).sensor()
  assert_true(other.physical_context() is Null)
  assert_true(other.physical_sub_context() is Missing)
  assert_true(other.user_label() is Null)
}

///|
test "sensor sampling fields retain their independent reported representations" {
  let uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
  let legacy = parse_resource(uri, {
    "SensingFrequency": 0, "AveragingInterval": "PT1M", "ReadingType": "Temperature",
  }).sensor()
  assert_true(legacy.sensing_frequency() is Value(0.0))
  assert_true(legacy.sensing_interval() is Missing)
  assert_true(legacy.implementation() is Missing)

  let duration = parse_resource(uri, {
    "SensingInterval": "PT0.750S", "Implementation": "FutureAcquisition",
  }).sensor()
  assert_true(duration.sensing_frequency() is Missing)
  assert_true(duration.sensing_interval() is Value("PT0.750S"))
  assert_true(duration.implementation() is Value("FutureAcquisition"))

  let unavailable = parse_resource(uri, {
    "SensingFrequency": null, "SensingInterval": null, "Implementation": null,
  }).sensor()
  assert_true(unavailable.sensing_frequency() is Null)
  assert_true(unavailable.sensing_interval() is Null && unavailable.implementation() is Null)
}

///|
async test "absent and empty chassis sensor collections leave legacy links alone" {
  let owner = "/redfish/v1/Chassis/rack-4"
  let page = owner + "/Sensors"
  let requests = []
  let client = drive_volume_fixture(
    Map([(page, (200, "{\"Members\":[]}"))]),
    requests,
  )
  let legacy : Json = { "@odata.id": @json.to_json(owner + "/Thermal") }
  let chassis = parse_resource(owner, { "Thermal": legacy }).chassis_info()
  let absent = chassis.sensors(client)
  assert_true(absent.items is Null)
  assert_true(absent.failures.is_empty())
  assert_true(client.sensors(chassis.resource) is Missing)
  assert_true(requests.is_empty())
  let empty_chassis = parse_resource(owner, {
    "Thermal": legacy,
    "Sensors": { "@odata.id": @json.to_json(page) },
  }).chassis_info()
  let empty = empty_chassis.sensors(client)
  assert_true(empty.items is Null)
  assert_true(empty.failures.is_empty())
  assert_eq(requests, [page])
  requests.clear()
  assert_true(client.sensors(empty_chassis.resource) is Value([]))
  assert_eq(requests, [page])
}
