///|
/// Count entries, preserving missing and null without printing identifiers or raw JSON.
fn[T] count(field : @moonredfish.Field[Array[T]]) -> String {
  match field {
    Missing => "missing"
    Null => "null"
    Value(items) => items.length().to_string()
  }
}

///|
fn[T : Show] field_text(field : @moonredfish.Field[T]) -> String {
  match field {
    Missing => "missing"
    Null => "null"
    Value(value) => value.to_string()
  }
}

///|
fn reported_status_text(
  status : @moonredfish.Field[@moonredfish.Health],
) -> String {
  match status {
    Missing => "missing"
    Null => "null"
    Value(s) =>
      "State=\{field_text(s.state)} Health=\{field_text(s.health)} HealthRollup=\{field_text(s.health_rollup)}"
  }
}

///|
async fn bundled_demo_fan() -> @moonredfish.Fan {
  let archive = @snapshot_archive.load("tools/fixtures/power-cooling-locations.json", "synthetic fan")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  client.get("/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1").fan()
}

///|
async fn offline_fan_properties_demo() -> Unit {
  let fan = bundled_demo_fan()
  println("FanDiameterMm=\{field_text(fan.diameter_mm())}")
  println("PhysicalContext=\{quoted_field_text(fan.physical_context())}")
  println("Replaceable=\{field_text(fan.replaceable())}")
  println("HotPluggable=\{field_text(fan.hot_pluggable())}")
  println("LocationIndicatorActive=\{field_text(fan.location_indicator_active())}")
}

///|
fn synthetic_battery_identity_demo() -> Unit raise @moonredfish.RedfishError {
  let battery = @moonredfish.parse_resource("/redfish/v1/Chassis/demo/PowerSubsystem/Batteries/A", {
    "@odata.type": "#Battery.v1_5_0.Battery",
    "Manufacturer": " Demo Battery Works ",
    "Model": "CellPack-02",
    "PartNumber": "0007-PN",
    "SparePartNumber": "0009-SP",
    "SerialNumber": "000012-SYN",
    "ProductionDate": "2025-01-16T09:08:07.1200+05:30",
    "ServicedDate": "2025-02-21T18:15:00.000-03:30",
    "Version": "002-HW.B",
    "FirmwareVersion": "0007-FW.rc1",
    "Location": {
      "PartLocation": { "ServiceLabel": "DEMO-BAT-00", "LocationOrdinalValue": 0 },
      "PartLocationContext": "Battery tray", "Placement": { "RackOffset": 0, "RackOffsetUnits": "EIA_310" },
    },
    "LocationIndicatorActive": false, "HotPluggable": false, "Replaceable": true,
  }).battery()
  println("Manufacturer=\{quoted_field_text(battery.manufacturer())}")
  println("Model=\{quoted_field_text(battery.model())}")
  println("PartNumber=\{quoted_field_text(battery.part_number())}")
  println("SparePartNumber=\{quoted_field_text(battery.spare_part_number())}")
  println("SerialNumber=\{quoted_field_text(battery.serial_number())}")
  println("ProductionDate=\{quoted_field_text(battery.production_date())}")
  println("ServicedDate=\{quoted_field_text(battery.serviced_date())}")
  println("Version (hardware)=\{quoted_field_text(battery.hardware_version())}")
  println("FirmwareVersion=\{quoted_field_text(battery.firmware_version())}")
  print_equipment_location(battery.location())
  println("LocationIndicatorActive=\{field_text(battery.location_indicator_active())}")
  println("HotPluggable=\{field_text(battery.hot_pluggable())}")
  println("Replaceable=\{field_text(battery.replaceable())}")
}

///|
async fn offline_fan_identity_demo() -> Unit {
  let fan = bundled_demo_fan()
  println("Manufacturer=\{quoted_field_text(fan.manufacturer())}")
  println("Model=\{quoted_field_text(fan.model())}")
  println("PartNumber=\{quoted_field_text(fan.part_number())}")
  println("SparePartNumber=\{quoted_field_text(fan.spare_part_number())}")
  println("SerialNumber=\{quoted_field_text(fan.serial_number())}")
}

///|
async fn offline_fan(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "fan")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let fan = client.get(uri).fan()
  println("rated speed (RPM)=\{field_text(fan.rated_speed_rpm())}")
  println("rated secondary speed (RPM)=\{field_text(fan.rated_secondary_speed_rpm())}")
  println("primary speed (%)=\{sensor_reading_text(fan.speed_percent)}")
  match fan.secondary_speed_percent() {
    Missing => println("secondary speed excerpt=missing")
    Null => println("secondary speed excerpt=null")
    Value(speed) => {
      println("secondary speed (%)=\{field_text(speed.sensor.reading)}")
      println("secondary speed (RPM)=\{field_text(speed.speed_rpm)}")
    }
  }
  print_electrical_excerpt("PowerWatts", fan.power_watts(), power =>
    "Reading (W)=\{field_text(power.sensor.reading)}")
}

///|
async fn offline_chassis_thermal(
  path : String,
  chassis_uri : String,
  chassis_only~ : Bool = false,
) -> Unit {
  let archive = @snapshot_archive.load(path, "thermal subsystem")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let chassis = client.get(chassis_uri)
  if chassis_only {
    let profile = chassis.chassis_info().thermal_profile()
    println("ASHRAE environmental class=\{quoted_field_text(profile.environmental_class)}")
    println("thermal path direction=\{quoted_field_text(profile.thermal_direction)}")
    println("thermal management by parent=\{field_text(profile.thermal_managed_by_parent)}")
    return
  }
  match client.thermal_subsystem(chassis) {
    Missing => println("thermal subsystem: missing")
    Null => println("thermal subsystem: null")
    Value(raw) => {
      let thermal = raw.thermal_subsystem()
      println(
        "thermal subsystem status: \{reported_status_text(thermal.status)}",
      )
      println(
        "fan full-speed override setting: \{field_text(thermal.fans_full_speed_override_enable())}",
      )
      let groups = thermal.coolant_connector_redundancy
      println("coolant connector groups: \{count(groups)}")
      if groups is Value(declared) {
        for group in declared {
          println(
            "  \{field_text(group.group_name)}: declared members=\{count(group.member_links)} | group status: \{reported_status_text(group.status)}",
          )
        }
      }
    }
  }
}

///|
fn quoted_field_text(field : @moonredfish.Field[String]) -> String {
  match field {
    Missing => "missing"
    Null => "null"
    Value(s) => Json::string(s).stringify()
  }
}

///|
fn print_coolant(
  owner : String,
  report : @moonredfish.Field[@moonredfish.Coolant],
) -> Unit {
  match report {
    Missing => println("\{owner} coolant: missing")
    Null => println("\{owner} coolant: null")
    Value(c) => {
      println("\{owner} coolant: type=\{quoted_field_text(c.coolant_type)}")
      println(
        "  additive name=\{quoted_field_text(c.additive_name)} | additive percent by volume=\{field_text(c.additive_percent)}",
      )
      println(
        "  service hours=\{field_text(c.service_hours)} | rated service hours=\{field_text(c.rated_service_hours)}",
      )
      println(
        "  density (kg/m³)=\{field_text(c.density_kg_per_cubic_meter)} | specific heat (kJ/(kg·K))=\{field_text(c.specific_heat_kj_per_kg_k)}",
      )
      println("  serviced date=\{quoted_field_text(c.serviced_date)}")
    }
  }
}

///|
fn sensor_reading_text(
  field : @moonredfish.Field[@moonredfish.SensorReading],
) -> String {
  match field {
    Missing => "missing"
    Null => "null"
    Value(excerpt) =>
      match excerpt.reading {
        Missing => "reading missing"
        Null => "reading null"
        Value(value) => value.to_string()
      }
  }
}

///|
fn[T] print_supply_rows(
  label : String,
  rows : @moonredfish.Field[Array[@moonredfish.Field[T]]],
  describe : (T) -> String,
) -> Unit {
  match rows {
    Missing => println("    \{label}s=missing")
    Null => println("    \{label}s=null")
    Value([]) => println("    \{label}s=[]")
    Value(entries) =>
      for row in entries {
        match row {
          Missing => println("    \{label}=missing")
          Null => println("    \{label}=null")
          Value(entry) => println("    " + describe(entry))
        }
      }
  }
}

///|
fn print_supply_service_info(supply : @moonredfish.PowerSupply) -> Unit {
  println(
    "    current part number=\{quoted_field_text(supply.part_number)} | spare part number=\{quoted_field_text(supply.spare_part_number)}",
  )
  println(
    "    firmware version=\{quoted_field_text(supply.firmware_version)} | reported hot-plug capability=\{field_text(supply.hot_pluggable)}",
  )
}

///|
fn rail_reading_at(rows : Array[@moonredfish.SensorReading], index : Int) -> String {
  match rows.get(index) {
    None => "no entry"
    Some(row) if row.json is Null => "null excerpt"
    Some(row) => field_text(row.reading)
  }
}

///|
fn print_sensor_thresholds(thresholds : @moonredfish.Field[@moonredfish.SensorThresholds]) -> Unit {
  match thresholds {
    Missing => println("sensor thresholds=missing")
    Null => println("sensor thresholds=null")
    Value(t) => {
      for (level, entry) in [
        ("LowerCaution", t.lower_caution),
        ("LowerCautionUser", t.lower_caution_user),
        ("LowerCritical", t.lower_critical),
        ("LowerCriticalUser", t.lower_critical_user),
        ("LowerFatal", t.lower_fatal),
        ("UpperCaution", t.upper_caution),
        ("UpperCautionUser", t.upper_caution_user),
        ("UpperCritical", t.upper_critical),
        ("UpperCriticalUser", t.upper_critical_user),
        ("UpperFatal", t.upper_fatal),
      ] {
        let text = match entry {
          Missing => "missing"
          Null => "null"
          Value(threshold) =>
            match threshold.reading {
              Missing => "reading missing"
              Null => "reading null"
              Value(reading) => reading.to_string()
            }
        }
        println("alarm threshold (\{level})=\{text}")
        if entry is Value(t) {
          match (t.activation, t.dwell_time, t.hysteresis_duration, t.hysteresis_reading) {
            (Missing, Missing, Missing, Missing) => ()
            (activation, dwell, duration, offset) => {
              println("  activation=\{quoted_field_text(activation)} | dwell time=\{quoted_field_text(dwell)}")
              println("  hysteresis duration=\{quoted_field_text(duration)} | hysteresis offset (reading units)=\{field_text(offset)}")
            }
          }
        }
      }
    }
  }
}

///|
async fn offline_sensor_identity_demo() -> Unit {
  let archive = @snapshot_archive.load("tools/fixtures/power-cooling-locations.json", "sensor identity")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let sensor = client.get("/redfish/v1/Chassis/rack/Sensors/input-current").sensor()
  println("Manufacturer=\{quoted_field_text(sensor.manufacturer())}")
  println("Model=\{quoted_field_text(sensor.model())}")
  println("PartNumber=\{quoted_field_text(sensor.part_number())}")
  println("SparePartNumber=\{quoted_field_text(sensor.spare_part_number())}")
  println("SKU=\{quoted_field_text(sensor.sku())}")
  println("SerialNumber=\{quoted_field_text(sensor.serial_number())}")
}

///|
async fn offline_sensor_reading(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "sensor reading")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let sensor = client.get(uri).sensor()
  println("reading=\{field_text(sensor.reading)}")
  println("units=\{quoted_field_text(sensor.reading_units)}")
  println("sensor enabled=\{field_text(sensor.enabled())}")
  println("reported speed (RPM)=\{field_text(sensor.speed_rpm())}")
  println("sensor status: \{reported_status_text(sensor.status)}")
  match sensor.sensor_group() {
    Missing => println("sensor group: missing")
    Null => println("sensor group: null")
    Value(group) => {
      println("sensor group: name=\{quoted_field_text(group.group_name)} | declared members=\{count(group.member_links)}")
      println("group status: \{reported_status_text(group.status)}")
    }
  }
  println("reading time=\{quoted_field_text(sensor.reading_time())}")
  println("calibration offset (reading units)=\{field_text(sensor.calibration_offset())}")
  println("last calibration time=\{quoted_field_text(sensor.calibration_time())}")
  println("legacy sampling interval (SensingFrequency, unit unspecified)=\{field_text(sensor.sensing_frequency())}")
  println("sampling interval (duration)=\{quoted_field_text(sensor.sensing_interval())}")
  println("sensor implementation=\{quoted_field_text(sensor.implementation())}")
  println("reading range minimum=\{field_text(sensor.reading_range_min())}")
  println("reading range maximum=\{field_text(sensor.reading_range_max())}")
  println("equipment allowable minimum=\{field_text(sensor.min_allowable_operating_value())}")
  println("equipment allowable maximum=\{field_text(sensor.max_allowable_operating_value())}")
  println("adjusted allowable minimum=\{field_text(sensor.adjusted_min_allowable_operating_value())}")
  println("adjusted allowable maximum=\{field_text(sensor.adjusted_max_allowable_operating_value())}")
  print_sensor_thresholds(sensor.thresholds())
  println("legacy accuracy (estimated error, +/- %)=\{field_text(sensor.legacy_accuracy_percent())}")
  println("reported related item count=\{field_text(sensor.related_item_count())}")
  println("reading accuracy (reading units)=\{field_text(sensor.reading_accuracy())}")
  println("precision (significant digits)=\{field_text(sensor.precision())}")
  println("reading basis=\{quoted_field_text(sensor.reading_basis())}")
  println("reported average (reading units)=\{field_text(sensor.average_reading())}")
  println("averaging interval=\{quoted_field_text(sensor.averaging_interval())}")
  println("averaging interval achieved=\{field_text(sensor.averaging_interval_achieved())}")
  println("historical peak (reading units)=\{field_text(sensor.peak_reading())}")
  println("historical peak time=\{quoted_field_text(sensor.peak_reading_time())}")
  println("historical low (reading units)=\{field_text(sensor.lowest_reading())}")
  println("historical low time=\{quoted_field_text(sensor.lowest_reading_time())}")
  println("interval low (reading units)=\{field_text(sensor.lowest_interval_reading())}")
  println("interval peak (reading units)=\{field_text(sensor.peak_interval_reading())}")
  println("sensor reset time=\{quoted_field_text(sensor.sensor_reset_time())}")
  println("lifetime reading (reading units)=\{field_text(sensor.lifetime_reading())}")
  println("lifetime start time=\{quoted_field_text(sensor.lifetime_start_datetime())}")
  if sensor.reading_type is Value("Current") || sensor.reading_type is Value("Voltage") {
    println("total harmonic distortion (%)=\{field_text(sensor.thd_percent())}")
    println("crest factor (unitless)=\{field_text(sensor.crest_factor())}")
  }
  if sensor.reading_type is Value("Power") {
    println("legacy power load (%)=\{field_text(sensor.load_percent())}")
    println("apparent power (VA)=\{field_text(sensor.apparent_va())}")
    println("reactive power (VAR)=\{field_text(sensor.reactive_var())}")
    println("power factor (unitless)=\{field_text(sensor.power_factor())}")
    println("phase angle (degrees)=\{field_text(sensor.phase_angle_degrees())}")
  }
  if sensor.reading_type is Value("EnergykWh") {
    println("apparent energy (kVAh)=\{field_text(sensor.apparent_kvah())}")
    println("reactive energy (kVARh)=\{field_text(sensor.reactive_kvarh())}")
  }
  println("sensor conductor combination=\{quoted_field_text(sensor.electrical_context())}")
  println("monitored input voltage type=\{quoted_field_text(sensor.voltage_type())}")
  if sensor.resource.name is Some(name) {
    println("resource name=\{Json::string(name).stringify()}")
  }
  println("measurement physical context=\{quoted_field_text(sensor.physical_context())}")
  println("measurement physical sub-context=\{quoted_field_text(sensor.physical_sub_context())}")
  println("user label=\{quoted_field_text(sensor.user_label())}")
}

///|
async fn offline_chassis_power(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "chassis power specifications")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let profile = client.get(uri).chassis_info().power_profile()
  println("total power lower bound (W)=\{field_text(profile.min_power_watts)}")
  println("total power upper bound (W)=\{field_text(profile.max_power_watts)}")
  println("powered by containing chassis=\{field_text(profile.powered_by_parent)}")
}

///|
async fn offline_environment_power(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "environment power")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let metrics = client.get_environment_metrics(uri)
  println("measured power (W)=\{sensor_reading_text(metrics.power_watts)}")
  println("reported power limit (W)=\{field_text(metrics.power_limit_set_point_watts())}")
}

///|
async fn offline_power_rails(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "power supply rails")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let supply = client.get(uri).power_supply()
  let rails = supply.output_rails()
  let (source, metrics) = try supply.metrics(client) catch {
    @moonredfish.HttpStatus(404) => ("not captured", None)
    err => raise err
  } noraise {
    Missing => ("missing", None)
    Null => ("null", None)
    Value(m) => (m.resource.uri, Some(m))
  }
  println("PSU=\{uri} | Metrics=\{source}")
  let (counts, currents, powers, volts) = match metrics {
    Some(m) => {
      println("reported total output (W)=\{sensor_reading_text(m.output_power_watts)}")
      (
        "current=\{count(m.rail_current_amps)} | power=\{count(m.rail_power_watts)} | voltage=\{count(m.rail_voltage_volts)}",
        m.rail_current_amps.value().unwrap_or([]),
        m.rail_power_watts.value().unwrap_or([]),
        m.rail_voltage_volts.value().unwrap_or([]),
      )
    }
    None => ("current=unavailable | power=unavailable | voltage=unavailable", [], [], [])
  }
  println("entries: output rails=\{count(rails)} | \{counts}")
  let descriptions = rails.value().unwrap_or([])
  let n = descriptions.length().max(currents.length()).max(powers.length()).max(volts.length())
  if [descriptions.length(), currents.length(), powers.length(), volts.length()].any(length => length != n) {
    println("Columns have different numbers of captured entries. Each row uses the original index. No entry means no captured slot.")
  }
  for index in 0..<n {
    let description = match descriptions.get(index) {
      None => "description=no entry"
      Some(Null) => "description=null"
      Some(Missing) => "description=missing"
      Some(Value(rail)) =>
        "nominal (V)=\{field_text(rail.nominal_voltage)} | context=\{quoted_field_text(rail.physical_context)}"
    }
    println("rail[\{index}] \{description} | current (A)=\{rail_reading_at(currents, index)} | power (W)=\{rail_reading_at(powers, index)} | voltage (V)=\{rail_reading_at(volts, index)}")
  }
}

///|
fn print_input_phase(
  key : String,
  unit : String,
  field : @moonredfish.Field[@moonredfish.SensorReading],
) -> Unit raise @moonredfish.RedfishError {
  let source = match field {
    Value(excerpt) => " | DataSourceUri=" + quoted_field_text(excerpt.data_source_uri())
    _ => ""
  }
  println("  \{key} (\{unit})=\{sensor_reading_text(field)}\{source}")
}

///|
fn percent_excerpt_text(e : @moonredfish.SensorReading) -> String raise @moonredfish.RedfishError {
  "Reading (%)=\{field_text(e.reading)} | DataSourceUri=\{quoted_field_text(e.data_source_uri())}"
}

///|
fn power_excerpt_text(e : @moonredfish.SensorPowerExcerpt) -> String raise @moonredfish.RedfishError {
  "Reading (W)=\{field_text(e.sensor.reading)} | ApparentVA (VA)=\{field_text(e.apparent_va)} | DataSourceUri=\{quoted_field_text(e.sensor.data_source_uri())}"
}

///|
fn energy_excerpt_text(e : @moonredfish.SensorEnergykWhExcerpt) -> String raise @moonredfish.RedfishError {
  "Reading (kWh)=\{field_text(e.sensor.reading)} | LifetimeReading (kWh)=\{field_text(e.lifetime_kwh)} | DataSourceUri=\{quoted_field_text(e.sensor.data_source_uri())}"
}

///|
fn[T] print_electrical_excerpt(
  key : String,
  report : @moonredfish.Field[T],
  describe : (T) -> String raise @moonredfish.RedfishError,
) -> Unit raise @moonredfish.RedfishError {
  match report {
    Missing => println("\{key}=missing")
    Null => println("\{key}=null")
    Value(excerpt) => println("\{key}: \{describe(excerpt)}")
  }
}

///|
fn[T] print_phase_pairs(
  key : String,
  group : @moonredfish.Field[@moonredfish.PolyphaseExcerpts[T]],
  describe : (T) -> String raise @moonredfish.RedfishError,
) -> Unit raise @moonredfish.RedfishError {
  match group {
    Missing => println("\{key}=missing")
    Null => println("\{key}=null")
    Value(pairs) => {
      println(key)
      print_electrical_excerpt("  Line1ToLine2", pairs.line1_to_line2, describe)
      print_electrical_excerpt("  Line1ToNeutral", pairs.line1_to_neutral, describe)
      print_electrical_excerpt("  Line2ToLine3", pairs.line2_to_line3, describe)
      print_electrical_excerpt("  Line2ToNeutral", pairs.line2_to_neutral, describe)
      print_electrical_excerpt("  Line3ToLine1", pairs.line3_to_line1, describe)
      print_electrical_excerpt("  Line3ToNeutral", pairs.line3_to_neutral, describe)
    }
  }
}

///|
fn print_phase_current_and_voltage(
  current : @moonredfish.Field[@moonredfish.PolyphaseCurrentReadings],
  voltage : @moonredfish.Field[@moonredfish.PolyphaseVoltageReadings],
) -> Unit raise @moonredfish.RedfishError {
  match current {
    Missing => println("PolyPhaseCurrentAmps=missing")
    Null => println("PolyPhaseCurrentAmps=null")
    Value(phases) => {
      println("PolyPhaseCurrentAmps")
      print_input_phase("Line1", "A", phases.line1)
      print_input_phase("Line2", "A", phases.line2)
      print_input_phase("Line3", "A", phases.line3)
      print_input_phase("Neutral", "A", phases.neutral)
    }
  }
  match voltage {
    Missing => println("PolyPhaseVoltage=missing")
    Null => println("PolyPhaseVoltage=null")
    Value(phases) => {
      println("PolyPhaseVoltage")
      print_input_phase("Line1ToLine2", "V", phases.line1_to_line2)
      print_input_phase("Line1ToNeutral", "V", phases.line1_to_neutral)
      print_input_phase("Line2ToLine3", "V", phases.line2_to_line3)
      print_input_phase("Line2ToNeutral", "V", phases.line2_to_neutral)
      print_input_phase("Line3ToLine1", "V", phases.line3_to_line1)
      print_input_phase("Line3ToNeutral", "V", phases.line3_to_neutral)
    }
  }
}

///|
fn print_electrical_totals(
  power : @moonredfish.Field[@moonredfish.SensorPowerExcerpt],
  energy : @moonredfish.Field[@moonredfish.SensorEnergykWhExcerpt],
) -> Unit raise @moonredfish.RedfishError {
  print_electrical_excerpt("PowerWatts", power, power_excerpt_text)
  print_electrical_excerpt("EnergykWh", energy, energy_excerpt_text)
}

///|
fn name_list_text(names : @moonredfish.Field[Array[@moonredfish.Field[String]]]) -> String {
  match names {
    Missing => "missing"
    Null => "null"
    Value(items) => "[" + items.map(quoted_field_text).join(", ") + "]"
  }
}

///|
fn print_electrical_consumers(
  context : @moonredfish.Field[String],
  names : @moonredfish.Field[Array[@moonredfish.Field[String]]],
) -> Unit {
  println("electrical context=\{quoted_field_text(context)}")
  println("electrical consumer names=\{name_list_text(names)}")
}

///|
async fn offline_outlet_phases(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "outlet phases")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let outlet = client.get_outlet(uri)
  println("Outlet=\{outlet.resource.uri}")
  print_phase_current_and_voltage(outlet.polyphase_current_amps(), outlet.polyphase_voltage_volts())
  print_electrical_totals(outlet.total_power_excerpt(), outlet.total_energy_excerpt())
  println("user label=\{quoted_field_text(outlet.user_label())}")
  println("power state=\{quoted_field_text(outlet.power_state())}")
  println("power state in transition=\{field_text(outlet.power_state_in_transition())}")
  print_electrical_consumers(outlet.electrical_context(), outlet.electrical_consumer_names())
}

///|
async fn offline_circuit_phases(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "circuit phases")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let circuit = client.get_circuit(uri)
  println("Circuit=\{circuit.resource.uri}")
  print_phase_current_and_voltage(circuit.polyphase_current_amps(), circuit.polyphase_voltage_volts())
  print_phase_pairs("PolyPhasePowerWatts", circuit.polyphase_power_watts(), power_excerpt_text)
  print_phase_pairs("PolyPhaseEnergykWh", circuit.polyphase_energy_kwh(), energy_excerpt_text)
  print_electrical_totals(circuit.total_power_excerpt(), circuit.total_energy_excerpt())
  print_electrical_excerpt("UnbalancedCurrentPercent", circuit.unbalanced_current_percent(), percent_excerpt_text)
  print_electrical_excerpt("UnbalancedVoltagePercent", circuit.unbalanced_voltage_percent(), percent_excerpt_text)
  print_electrical_consumers(circuit.electrical_context(), circuit.electrical_consumer_names())
  println("phase wiring type=\{quoted_field_text(circuit.phase_wiring_type())}")
  println("voltage type=\{quoted_field_text(circuit.voltage_type())}")
  println("plug type=\{quoted_field_text(circuit.plug_type())}")
  println("nominal voltage=\{quoted_field_text(circuit.nominal_voltage)}")
  println("user label=\{quoted_field_text(circuit.user_label())}")
  println("critical circuit=\{field_text(circuit.critical_circuit())}")
  println("electrical source name=\{quoted_field_text(circuit.electrical_source_name())}")
  println("breaker state=\{quoted_field_text(circuit.breaker_state())}")
  println("power state=\{quoted_field_text(circuit.power_state())}")
  println("power state in transition=\{field_text(circuit.power_state_in_transition())}")
}

///|
async fn print_supply_input_phases(
  supply : @moonredfish.PowerSupply,
  client : @moonredfish.Client,
) -> Unit {
  let metrics = try supply.metrics(client) catch {
    @moonredfish.HttpStatus(404) => { println("Metrics=not captured"); return }
    err => raise err
  } noraise {
    Missing => { println("Metrics=missing"); return }
    Null => { println("Metrics=null"); return }
    Value(report) => report
  }
  println("Metrics=\{metrics.resource.uri}")
  print_phase_current_and_voltage(metrics.polyphase_current_amps(), metrics.polyphase_voltage_volts())
  print_phase_pairs("PolyPhasePowerWatts", metrics.input_phase_power_excerpts(), power_excerpt_text)
  print_phase_pairs("PolyPhaseEnergykWh", metrics.input_phase_energy_excerpts(), energy_excerpt_text)
  print_electrical_excerpt("InputPowerWatts", metrics.input_power_excerpt(), power_excerpt_text)
  print_electrical_excerpt("OutputPowerWatts", metrics.output_power_excerpt(), power_excerpt_text)
  print_electrical_excerpt("EnergykWh", metrics.total_energy_excerpt(), energy_excerpt_text)
  match metrics.output_rail_power_excerpts() {
    Missing => println("RailPowerWatts=missing")
    Null => println("RailPowerWatts=null")
    Value(rails) => {
      println("RailPowerWatts entries=\{rails.length()}")
      for index, rail in rails {
        print_electrical_excerpt("  RailPowerWatts[\{index}]", rail, power_excerpt_text)
      }
    }
  }
}

///|
async fn offline_power_input(path : String, form : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "power supply input")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  match form {
    "legacy" =>
      match client.get(uri).power().power_supplies {
        Missing => println("legacy supplies=missing")
        Null => println("legacy supplies=null")
        Value(supplies) => {
          println("legacy supplies=\{supplies.length()}")
          for supply in supplies {
            println(
              "  member=\{quoted_field_text(supply.member_id)} | supply type=\{quoted_field_text(supply.power_supply_type)} | supported line voltage category=\{quoted_field_text(supply.line_input_voltage_type)} | reported line input (V)=\{field_text(supply.line_input_voltage)}",
            )
            print_supply_service_info(supply)
            println(
              "    measured input (W)=\{field_text(supply.power_input_watts())} | measured output (W)=\{field_text(supply.power_output_watts())} | measured efficiency (%)=\{field_text(supply.efficiency_percent())}",
            )
            println(
              "    average output (W)=\{field_text(supply.last_power_output_watts)} | rated capacity (W)=\{field_text(supply.power_capacity_watts)}",
            )
            println("    reported related item count=\{field_text(supply.related_item_count())} | reported redundancy count=\{field_text(supply.redundancy_count())}")
            print_supply_rows("input range", supply.legacy_input_ranges(), row =>
              "input type=\{quoted_field_text(row.input_type)} | min voltage (V)=\{field_text(row.minimum_voltage)} | max voltage (V)=\{field_text(row.maximum_voltage)} | min frequency (Hz)=\{field_text(row.minimum_frequency_hz)} | max frequency (Hz)=\{field_text(row.maximum_frequency_hz)} | rated output (W)=\{field_text(row.output_wattage)}",
            )
          }
        }
      }
    "modern" => {
      let supply = client.get(uri).power_supply()
      println(
        "modern supply=\{quoted_field_text(supply.id)} | supply type=\{quoted_field_text(supply.power_supply_type)} | detected nominal input category=\{quoted_field_text(supply.input_nominal_voltage_type)}",
      )
      println(
        "    line input status=\{quoted_field_text(supply.line_input_status())} | single-line nominal output category=\{quoted_field_text(supply.output_nominal_voltage_type())} | declared output rail entries=\{count(supply.output_rails())}",
      )
      println("    hardware version=\{quoted_field_text(supply.hardware_version())}")
      print_supply_service_info(supply)
      print_supply_rows("input range", supply.modern_input_ranges(), row =>
        "nominal voltage category=\{quoted_field_text(row.nominal_voltage_type)} | rated capacity (W)=\{field_text(row.capacity_watts)}",
      )
      print_supply_rows("efficiency rating", supply.efficiency_ratings(), row =>
        "load (%)=\{field_text(row.load_percent)} | rated efficiency (%)=\{field_text(row.efficiency_percent)}",
      )
    }
    "phases" => print_supply_input_phases(client.get(uri).power_supply(), client)
    _ => fail("expected legacy, modern or phases for the saved power supply input")
  }
}

///|
fn print_equipment_location(report : @moonredfish.Field[@moonredfish.EquipmentLocation]) -> Unit {
  match report {
    Missing => println("location=missing")
    Null => println("location=null")
    Value(location) => {
      println("service label=\{quoted_field_text(location.component.service_label)}")
      println("part location context=\{quoted_field_text(location.component.part_location_context)}")
      println("part location ordinal=\{field_text(location.location_ordinal_value)}")
      println("rack offset=\{field_text(location.rack_offset)} | units=\{quoted_field_text(location.rack_offset_units)}")
    }
  }
}

///|
fn synthetic_supermicro_chassis_demo() -> Unit raise @moonredfish.RedfishError {
  let chassis = @moonredfish.parse_resource("/redfish/v1/Chassis/demo", {
    "@odata.type": "#Chassis.v1_28_0.Chassis",
    "SerialNumber": "DEMO-enclosure",
    "UUID": "00000000-0000-4000-8000-000000000001",
    "Oem": {
      "Supermicro": {
        "BoardID": "0x00bA",
        "BoardSerialNumber": "0007-DEMO",
        "GUID": "00000000-0000-4000-8000-00000000aBcD",
      },
    },
  }).chassis_info()
  if chassis.supermicro_identifiers() is Value(ids) {
    println("Supermicro BoardID=\{quoted_field_text(ids.board_id)}")
    println("Supermicro BoardSerialNumber=\{quoted_field_text(ids.board_serial_number)}")
    println("Supermicro GUID=\{quoted_field_text(ids.guid)}")
  }
}

///|
fn synthetic_controller_identity_demo() -> Unit raise @moonredfish.RedfishError {
  let controller = @moonredfish.parse_resource("/redfish/v1/Storage/demo/Controllers/A", {
    "@odata.type": "#StorageController.v1_11_0.StorageController",
    "Manufacturer": " Demo Controller Works ",
    "PartNumber": "0004-PN",
    "SKU": "0003-SKU",
    "SerialNumber": "0006-SYN",
    "AssetTag": " 0007-DEMO ",
    "IsLogical": false,
    "SpeedGbps": 22.5,
    "PCIeInterface": {
      "PCIeType": "Gen4", "MaxPCIeType": "Gen5", "LanesInUse": 4, "MaxLanes": 8,
    },
  }).storage_controller()
  println("Manufacturer=\{quoted_field_text(controller.manufacturer())}")
  println("PartNumber=\{quoted_field_text(controller.part_number())}")
  println("SKU=\{quoted_field_text(controller.sku())}")
  println("SerialNumber=\{quoted_field_text(controller.serial_number())}")
  println("AssetTag=\{quoted_field_text(controller.asset_tag())}")
  println("Logical controller=\{field_text(controller.is_logical())}")
  println("Maximum storage bus speed (Gbit/s)=\{field_text(controller.speed_gbps())}")
  match controller.pcie_interface() {
    Missing => println("Host PCIe interface=missing")
    Null => println("Host PCIe interface=null")
    Value(host) => {
      println("Host PCIe generation=\{field_text(host.pcie_type)} | maximum=\{field_text(host.max_pcie_type)}")
      println("Host PCIe lanes in use=\{field_text(host.lanes_in_use)} | maximum=\{field_text(host.max_lanes)}")
    }
  }
}

///|
fn synthetic_drive_identity_demo() -> Unit raise @moonredfish.RedfishError {
  let drive = @moonredfish.parse_resource("/redfish/v1/Drives/demo", {
    "@odata.type": "#Drive.v1_22_0.Drive",
    "AssetTag": " 0007-DEMO ",
    "SKU": "0003-SKU",
    "PartNumber": "0004-PN",
    "SparePartNumber": "0005-SP",
    "SerialNumber": "0006-SYN",
    "Revision": "REV-01",
    "FirmwareVersion": "0008-FW.a",
    "HardwareVersion": "0009-HW.C",
  }).drive()
  println("AssetTag=\{quoted_field_text(drive.asset_tag())}")
  println("SKU=\{quoted_field_text(drive.sku())}")
  println("PartNumber=\{quoted_field_text(drive.part_number)}")
  println("SparePartNumber=\{quoted_field_text(drive.spare_part_number())}")
  println("SerialNumber=\{quoted_field_text(drive.serial_number)}")
  println("Revision=\{quoted_field_text(drive.revision)}")
  println("FirmwareVersion=\{quoted_field_text(drive.firmware_version())}")
  println("HardwareVersion=\{quoted_field_text(drive.hardware_version())}")
}

///|
fn synthetic_storage_pool_types_demo() -> Unit raise @moonredfish.RedfishError {
  let pool = @moonredfish.parse_resource("/redfish/v1/StorageServices/demo/StoragePools/A", {
    "@odata.type": "#StoragePool.v1_9_2.StoragePool",
    "PoolType": ["Block"],
    "SupportedPoolTypes": ["File", "Block"],
    "SupportedProvisioningPolicies": ["Thin", "Fixed"],
    "SupportedRAIDTypes": ["RAID6", "RAID1", "FutureRAID"],
    "MaxBlockSizeBytes": 4096,
    "Compressed": false,
    "CompressionEnabled": true,
    "Deduplicated": true,
    "DeduplicationEnabled": false,
    "DefaultCompressionBehavior": true,
    "DefaultDeduplicationBehavior": true,
    "BlockSizeBytes": 512,
    "Identifier": {
      "DurableName": "00000000-0000-4000-8000-00000000aB17",
      "DurableNameFormat": "UUID",
    },
  }).storage_pool()
  println("PoolType (legacy)=\{name_list_text(pool.pool_type())}")
  println("SupportedPoolTypes=\{name_list_text(pool.supported_pool_types())}")
  println("SupportedProvisioningPolicies=\{name_list_text(pool.supported_provisioning_policies())}")
  println("SupportedRAIDTypes=\{name_list_text(pool.supported_raid_types())}")
  println("MaxBlockSizeBytes=\{field_text(pool.max_block_size_bytes())}")
  println("BlockSizeBytes (legacy)=\{field_text(pool.block_size_bytes())}")
  match pool.identifier() {
    Missing => println("Identifier=missing")
    Null => println("Identifier=null")
    Value(id) => {
      println("Identifier.DurableName=\{quoted_field_text(id.durable_name)}")
      println("Identifier.DurableNameFormat=\{quoted_field_text(id.durable_name_format)}")
    }
  }
  println("Compressed (legacy use)=\{field_text(pool.compressed())}")
  println("CompressionEnabled=\{field_text(pool.compression_enabled())}")
  println("Deduplicated (legacy use)=\{field_text(pool.deduplicated())}")
  println("DeduplicationEnabled=\{field_text(pool.deduplication_enabled())}")
  println("DefaultCompressionBehavior (child default)=\{field_text(pool.default_compression_behavior())}")
  println("DefaultDeduplicationBehavior (child default)=\{field_text(pool.default_deduplication_behavior())}")
}

///|
fn synthetic_storage_metrics_demo() -> Unit raise @moonredfish.RedfishError {
  let pool_uri = "/redfish/v1/Storage/demo/StoragePools/A"
  let pool_metrics = @moonredfish.parse_resource(pool_uri + "/Metrics", {
    "@odata.type": "#StoragePoolMetrics.v1_1_0.StoragePoolMetrics",
    "IOStatistics": { "ReadIORequests": 0 },
    "ConsistencyCheckErrorCount": 0, "RebuildErrorCount": 3, "StateChangeCount": 4,
  }).storage_pool_metrics()
  let storage = @moonredfish.parse_resource("/redfish/v1/Storage/demo/Metrics", {
    "@odata.type": "#StorageMetrics.v1_0_0.StorageMetrics",
    "StateChangeCount": 9,
  }).storage_metrics()
  println("Pool consistency check errors=\{field_text(pool_metrics.consistency_check_error_count())}")
  println("Pool rebuild errors=\{field_text(pool_metrics.rebuild_error_count())}")
  println("Pool Status.State changes=\{field_text(pool_metrics.state_change_count())}")
  println("Storage subsystem Status.State changes=\{field_text(storage.state_change_count())}")
  let pool = @moonredfish.parse_resource(pool_uri, {
    "IOStatistics": { "ReadIORequests": 7 },
  }).storage_pool()
  let service_uri = "/redfish/v1/StorageServices/demo"
  let service = @moonredfish.parse_resource(service_uri, {
    "IOStatistics": { "ReadIORequests": 45 },
  }).storage_service()
  let service_metrics = @moonredfish.parse_resource(service_uri + "/Metrics", {
    "IOStatistics": { "ReadIORequests": 18 },
  }).storage_service_metrics()
  println("StoragePool embedded ReadIORequests=\{saved_read_requests_text(pool.embedded_io_statistics())}")
  println("StoragePoolMetrics ReadIORequests=\{saved_read_requests_text(pool_metrics.io_statistics())}")
  println("StorageService embedded ReadIORequests=\{saved_read_requests_text(service.embedded_io_statistics())}")
  println("StorageServiceMetrics ReadIORequests=\{saved_read_requests_text(service_metrics.io_statistics())}")
}

///|
fn saved_read_requests_text(stats : @moonredfish.Field[@moonredfish.StorageIOStatistics]) -> String {
  match stats {
    Missing => "missing"
    Null => "null"
    Value(io) => field_text(io.read_io_requests)
  }
}

///|
fn synthetic_volume_metrics_demo() -> Unit raise @moonredfish.RedfishError {
  let metrics = @moonredfish.parse_resource("/redfish/v1/Storage/demo/Volumes/A/Metrics", {
    "@odata.type": "#VolumeMetrics.v1_2_0.VolumeMetrics",
    "IOStatistics": { "ReadIORequests": 11 },
    "ConsistencyCheckCount": 23, "ConsistencyCheckErrorCount": 0,
    "RebuildErrorCount": 2, "StateChangeCount": 5, "CorrectableIOReadErrorCount": 7,
  }).volume_metrics()
  println("Completed consistency checks=\{field_text(metrics.consistency_check_count())}")
  println("Consistency check errors=\{field_text(metrics.consistency_check_error_count())}")
  println("Rebuild errors=\{field_text(metrics.rebuild_error_count())}")
  println("Status.State changes=\{field_text(metrics.state_change_count())}")
  println("Correctable I/O read errors=\{field_text(metrics.correctable_io_read_error_count)}")
  let volume = @moonredfish.parse_resource("/redfish/v1/Storage/demo/Volumes/A", {
    "IOStatistics": { "ReadIORequests": 0 },
  }).volume()
  let fs_uri = "/redfish/v1/StorageServices/demo/FileSystems/A"
  let fs = @moonredfish.parse_resource(fs_uri, {
    "IOStatistics": { "ReadIORequests": 22 },
  }).file_system()
  let fs_metrics = @moonredfish.parse_resource(fs_uri + "/Metrics", {
    "IOStatistics": { "ReadIORequests": 3 },
  }).file_system_metrics()
  println("Volume embedded ReadIORequests=\{saved_read_requests_text(volume.embedded_io_statistics())}")
  println("VolumeMetrics ReadIORequests=\{saved_read_requests_text(metrics.io_statistics())}")
  println("FileSystem embedded ReadIORequests=\{saved_read_requests_text(fs.embedded_io_statistics())}")
  println("FileSystemMetrics ReadIORequests=\{saved_read_requests_text(fs_metrics.io_statistics())}")
}

///|
fn synthetic_volume_usage_demo() -> Unit raise @moonredfish.RedfishError {
  let volume = @moonredfish.parse_resource("/redfish/v1/Storage/demo/Volumes/A", {
    "@odata.type": "#Volume.v1_10_2.Volume",
    "Name": "Logical volume A",
    "DisplayName": "  Synthetic archive  ",
    "Manufacturer": "Demo Volume Works",
    "Model": "0007-VOL",
    "AccessCapabilities": ["Read", "Streaming", "FutureCapability", "Read"],
    "IOPerfModeEnabled": false,
    "VolumeUsage": "SystemData",
    "IsBootCapable": false,
    "LogicalUnitNumber": 0,
    "Compressed": false,
    "Deduplicated": true,
    "ProvisioningPolicy": "Thin",
    "MediaSpanCount": 4,
    "Connections": [{ "@odata.id": "/redfish/v1/StorageServices/demo/Connections/C1" }],
    "Connections@odata.count": 7,
    "RecoverableCapacitySourceCount": 0,
  }).volume()
  println("VolumeUsage=\{quoted_field_text(volume.volume_usage())}")
  println("IsBootCapable=\{field_text(volume.is_boot_capable())}")
  println("LogicalUnitNumber=\{field_text(volume.logical_unit_number())}")
  println("Compressed=\{field_text(volume.compressed())}")
  println("Deduplicated=\{field_text(volume.deduplicated())}")
  println("ProvisioningPolicy=\{quoted_field_text(volume.provisioning_policy())}")
  println("Media per secondary RAID span=\{field_text(volume.media_span_count())}")
  println("Connections@odata.count=\{field_text(volume.connections_count())}")
  println("RecoverableCapacitySourceCount=\{field_text(volume.recoverable_capacity_source_count())}")
  if volume.resource.name is Some(name) {
    println("Resource Name=\{Json::string(name).stringify()}")
  }
  println("DisplayName=\{quoted_field_text(volume.display_name())}")
  println("Manufacturer=\{quoted_field_text(volume.manufacturer())}")
  println("Model=\{quoted_field_text(volume.model())}")
  println("Reported storage access capabilities=\{name_list_text(volume.access_capabilities())}")
  println("I/O performance mode enabled=\{field_text(volume.io_perf_mode_enabled())}")
}

///|
fn synthetic_file_share_quota_demo() -> Unit raise @moonredfish.RedfishError {
  let resource = @moonredfish.parse_resource("/redfish/v1/StorageServices/demo/FileShares/A", {
    "@odata.type": "#FileShare.v1_3_0.FileShare",
    "FileShareQuotaType": "Hard",
    "FileShareRemainingQuotaBytes": 250,
    "FileShareTotalQuotaBytes": 1000,
    "RemainingCapacityPercent": 37,
    "FileSharingProtocols": ["SMBv3_1_1", "NFSv4_1"],
    "CASupported": false,
    "ReplicationEnabled": true,
    "Status": { "Health": "OK", "HealthRollup": "Warning", "State": "Enabled" },
    "LowSpaceWarningThresholdPercents": [50, 10, 25],
  })
  let share = resource.file_share()
  println("FileShareQuotaType=\{quoted_field_text(share.quota_type)}")
  println("FileShareRemainingQuotaBytes=\{field_text(share.remaining_quota_bytes)}")
  println("FileShareTotalQuotaBytes=\{field_text(share.total_quota_bytes)}")
  println("RemainingCapacityPercent=\{field_text(share.remaining_capacity_percent)}")
  let capabilities = resource.file_share_capabilities()
  println("FileSharingProtocols=\{name_list_text(capabilities.file_sharing_protocols)}")
  println("CASupported=\{field_text(capabilities.continuous_availability_supported)}")
  println("ReplicationEnabled=\{field_text(capabilities.replication_enabled)}")
  let report = resource.file_share_health()
  println("Status: \{reported_status_text(report.status)}")
  let thresholds = match report.low_space_warning_threshold_percents {
    Missing => "missing"
    Null => "null"
    Value(items) => "[" + items.map(field_text).join(", ") + "]"
  }
  println("LowSpaceWarningThresholdPercents=\{thresholds}")
}

///|
fn synthetic_storage_identifiers_demo() -> Unit raise @moonredfish.RedfishError {
  let storage = @moonredfish.parse_resource("/redfish/v1/Storage/demo", {
    "@odata.type": "#Storage.v1_21_0.Storage",
    "Identifiers": [
      { "DurableName": "00000000-0000-4000-8000-00000000aB01", "DurableNameFormat": "UUID" },
      null,
      { "DurableNameFormat": "NAA" },
    ],
  }).storage()
  print_storage_identifiers("Storage", storage.identifiers())
  let fs = @moonredfish.parse_resource("/redfish/v1/StorageServices/demo/FileSystems/A", {
    "@odata.type": "#FileSystem.v1_4_2.FileSystem",
    "Identifiers": [
      { "DurableName": "00000000-0000-4000-8000-00000000f501", "DurableNameFormat": "UUID" },
      { "DurableName": "6000000000000001", "DurableNameFormat": "NAA" },
    ],
    "ReplicaInfo": {
      "ReplicaRole": "Target",
      "ReplicaState": "Unsynchronized",
      "PercentSynced": 0,
      "SyncMaintained": false,
    },
    "RecoverableCapacitySourceCount": 5,
  }).file_system()
  print_storage_identifiers("FileSystem", fs.identifiers())
  println("FileSystem.RecoverableCapacitySourceCount=\{field_text(fs.recoverable_capacity_source_count())}")
  match fs.replica_info() {
    Missing => println("FileSystem.ReplicaInfo=missing")
    Null => println("FileSystem.ReplicaInfo=null")
    Value(info) => {
      println("FileSystem.ReplicaRole=\{quoted_field_text(info.role)}")
      println("FileSystem.ReplicaState=\{quoted_field_text(info.state)}")
      println("FileSystem.PercentSynced=\{field_text(info.percent_synced)}")
      println("FileSystem.SyncMaintained=\{field_text(info.sync_maintained)}")
    }
  }
}

///|
fn print_storage_identifiers(
  owner : String,
  identifiers : @moonredfish.Field[Array[@moonredfish.Field[@moonredfish.VolumeIdentifier]]],
) -> Unit {
  match identifiers {
    Missing => println("\{owner}.Identifiers=missing")
    Null => println("\{owner}.Identifiers=null")
    Value(rows) => {
      println("\{owner}.Identifiers entries=\{rows.length()}")
      for i, row in rows {
        match row {
          Missing => println("  [\{i}] missing")
          Null => println("  [\{i}] null")
          Value(id) =>
            println("  [\{i}] DurableName=\{quoted_field_text(id.durable_name)} DurableNameFormat=\{quoted_field_text(id.durable_name_format)}")
        }
      }
    }
  }
}

///|
async fn offline_storage_counts_demo() -> Unit {
  let archive = @snapshot_archive.load("tools/fixtures/controller-inventory.json", "storage counts")
  let uri = "/redfish/v1/Storage/count-demo"
  guard archive.resources.get(uri) is Some(body) else { fail("missing synthetic Storage record") }
  let storage = @moonredfish.parse_resource(uri, body).storage()
  println("Drives@odata.count=\{field_text(storage.drives_count())}")
  println("Redundancy@odata.count=\{field_text(storage.redundancy_count())}")
  println("StorageControllers@odata.count=\{field_text(storage.embedded_controllers_count())}")
  let service_uri = "/redfish/v1/StorageServices/count-demo"
  guard archive.resources.get(service_uri) is Some(record) else {
    fail("missing synthetic StorageService record")
  }
  let service = @moonredfish.parse_resource(service_uri, record).storage_service()
  println("StorageService.LinesOfService@odata.count=\{field_text(service.lines_of_service_count())}")
  println("StorageService.StorageSubsystems@odata.count=\{field_text(service.storage_subsystems_count())}")
  println("StorageService.SpareResourceSets@odata.count=\{field_text(service.spare_resource_sets_count())}")
  println("StorageService.Redundancy@odata.count=\{field_text(service.redundancy_count())}")
  match service.identifier() {
    Missing => println("StorageService.Identifier=missing")
    Null => println("StorageService.Identifier=null")
    Value(id) => {
      println("StorageService.Identifier.DurableName=\{quoted_field_text(id.durable_name)}")
      println("StorageService.Identifier.DurableNameFormat=\{quoted_field_text(id.durable_name_format)}")
    }
  }
  match service.line_of_service_collection_uris() {
    Missing => println("StorageService.LinesOfService=missing")
    Null => println("StorageService.LinesOfService=null")
    Value(uris) => println("StorageService.LinesOfService=\{Json::array(uris.map(Json::string)).stringify()}")
  }
}

///|
async fn offline_drive_physical_demo() -> Unit {
  let archive = @snapshot_archive.load("tools/fixtures/chassis-drives.json", "synthetic drives")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  for id in ["B", "A", "L"] {
    let drive = client.get("/redfish/v1/Drives/" + id).drive()
    println(
      "drive \{id}: DriveFormFactor=\{quoted_field_text(drive.drive_form_factor())} SlotFormFactor=\{quoted_field_text(drive.slot_form_factor())} RotationSpeedRPM=\{field_text(drive.rotation_speed_rpm())}",
    )
    println(
      "  Protocol=\{quoted_field_text(drive.protocol)} SlotCapableProtocols=\{name_list_text(drive.slot_capable_protocols())} Multipath=\{field_text(drive.multipath())}",
    )
    println(
      "  LocationIndicatorActive=\{field_text(drive.location_indicator_active())} IndicatorLED (legacy)=\{quoted_field_text(drive.indicator_led())} ReadyToRemove=\{field_text(drive.ready_to_remove())}",
    )
    println(
      "  WriteCacheEnabled=\{field_text(drive.write_cache_enabled())} HotspareReplacementMode=\{quoted_field_text(drive.hot_spare_replacement_mode())}",
    )
  }
}

///|
async fn offline_chassis_parts_demo() -> Unit {
  let archive = @snapshot_archive.load("tools/fixtures/power-cooling-locations.json", "synthetic chassis")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let chassis = client.get("/redfish/v1/Chassis/sled-demo").chassis_info()
  println("SKU=\{quoted_field_text(chassis.sku())}")
  println("part number=\{quoted_field_text(chassis.part_number)}")
  println("spare part number=\{quoted_field_text(chassis.spare_part_number())}")
  println("hardware version=\{quoted_field_text(chassis.hardware_version())}")
  println("reported replaceable=\{field_text(chassis.replaceable())}")
  println("reported hot-pluggable=\{field_text(chassis.hot_pluggable())}")
  println("reported ready to remove=\{field_text(chassis.ready_to_remove())}")
  println("electrical source names=\{name_list_text(chassis.electrical_source_names())}")
  println("heating/cooling equipment names=\{name_list_text(chassis.heating_cooling_equipment_names())}")
  println("LocationIndicatorActive=\{field_text(chassis.location_indicator_active())}")
  println("IndicatorLED (legacy)=\{quoted_field_text(chassis.indicator_led())}")
  println("reported Links.Drives@odata.count=\{field_text(chassis.linked_drives_count())}")
}

///|
async fn offline_chassis_dimensions(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "chassis dimensions")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let chassis = client.get(uri).chassis_info()
  let dims = chassis.dimensions()
  println("height (mm)=\{field_text(dims.height_mm)}")
  println("width (mm)=\{field_text(dims.width_mm)}")
  println("depth (mm)=\{field_text(dims.depth_mm)}")
  println("weight (kg)=\{field_text(dims.weight_kg)}")
  println("height (reported rack units)=\{field_text(dims.height_rack_units)}")
  if chassis.chassis_type is Value("Rack") {
    let mount = chassis.rack_mount()
    println("mounting capacity (rack units)=\{field_text(mount.capacity_units)}")
    println("usable mounting depth (mm)=\{field_text(mount.depth_mm)}")
    println("mounting width type=\{quoted_field_text(mount.width_type)}")
    println("rack unit type=\{quoted_field_text(mount.rack_units)}")
  }
}

///|
async fn offline_leak_detector_asset_demo() -> Unit {
  let archive = @snapshot_archive.load("tools/fixtures/power-cooling-locations.json", "synthetic leak detector")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let detector = client.get_leak_detector("/redfish/v1/Chassis/rack/LeakDetectors/LD1")
  println("user label=\{quoted_field_text(detector.user_label())}")
  print_equipment_location(detector.location())
  println("configured warning reaction=\{quoted_field_text(detector.warning_reaction_type())}")
  println("configured critical reaction=\{quoted_field_text(detector.critical_reaction_type())}")
  println("configured reaction delay (s)=\{field_text(detector.reaction_delay_seconds())}")
}

///|
async fn offline_pump_asset_demo() -> Unit {
  let archive = @snapshot_archive.load("tools/fixtures/power-cooling-locations.json", "synthetic pump")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let pump = client.get_pump("/redfish/v1/ThermalEquipment/CDUs/U1/Pumps/P1")
  println("asset tag=\{quoted_field_text(pump.asset_tag())}")
  println("user label=\{quoted_field_text(pump.user_label())}")
  print_equipment_location(pump.location())
  println("production date=\{quoted_field_text(pump.production_date())}")
  println("hardware version=\{quoted_field_text(pump.hardware_version())}")
  println("firmware version=\{quoted_field_text(pump.firmware_version)}")
  println("location indicator active=\{field_text(pump.location_indicator_active())}")
}

///|
async fn offline_distribution_asset(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "power distribution asset")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let unit = client.get_power_distribution(uri)
  println("distribution unit=\{unit.resource.uri}")
  println("asset tag=\{quoted_field_text(unit.asset_tag())}")
  print_equipment_location(unit.location())
  println("production date=\{quoted_field_text(unit.production_date())}")
  println("hardware version=\{quoted_field_text(unit.hardware_version())}")
  println("user label=\{quoted_field_text(unit.user_label())}")
  println("UUID=\{quoted_field_text(unit.uuid())}")
}

///|
fn print_component_location(report : @moonredfish.Field[@moonredfish.ComponentLocation]) -> Unit {
  match report {
    Missing => println("location=missing")
    Null => println("location=null")
    Value(location) => {
      println("service label=\{quoted_field_text(location.service_label)}")
      println("part location context=\{quoted_field_text(location.part_location_context)}")
    }
  }
}

///|
async fn offline_facility_location(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "facility location")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let facility = client.get_facility(uri)
  println("facility=\{facility.resource.uri}")
  print_component_location(facility.location())
}

///|
async fn offline_cooling_loop_asset(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "cooling loop asset")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let cooling = client.get_cooling_loop(uri)
  let name = match cooling.resource.json {
    { "Name": String(s), .. } => Json::string(s).stringify()
    { "Name": Null, .. } => "null"
    { "Name": _, .. } => fail("expected a string for the cooling loop name")
    _ => "missing"
  }
  println("resource name=\{name}")
  println("user label=\{quoted_field_text(cooling.user_label())}")
  println("location indicator active=\{field_text(cooling.location_indicator_active())}")
}

///|
async fn offline_cooling_unit_asset(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "cooling unit asset")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let unit = client.get_cooling_unit(uri)
  println("asset tag=\{quoted_field_text(unit.asset_tag)}")
  print_component_location(unit.location())
  println("production date=\{quoted_field_text(unit.production_date())}")
  println("hardware version=\{quoted_field_text(unit.hardware_version())}")
  println("firmware version=\{quoted_field_text(unit.firmware_version)}")
  println("user label=\{quoted_field_text(unit.user_label())}")
}

///|
async fn offline_connector_identity(path : String, uri : String) -> Unit {
  let archive = @snapshot_archive.load(path, "connector identity")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let connector = client.get_coolant_connector(uri)
  println("connector identity: \{connector.resource.uri}")
  println("  manufacturer=\{quoted_field_text(connector.manufacturer)}")
  println("  model=\{quoted_field_text(connector.model)}")
  println("  part number=\{quoted_field_text(connector.part_number)}")
  println("  spare part number=\{quoted_field_text(connector.spare_part_number)}")
  println("  serial number=\{quoted_field_text(connector.serial_number)}")
  println("  SKU=\{quoted_field_text(connector.sku())}")
  println("  location indicator active=\{field_text(connector.location_indicator_active())}")
}

///|
async fn offline_coolant(
  path : String,
  loop_uri : String,
  unit_uri : String,
  connector_uri : String?,
) -> Unit {
  let archive = @snapshot_archive.load(path, "coolant inventory")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  print_coolant("loop", client.get_cooling_loop(loop_uri).coolant())
  print_coolant("unit", client.get_cooling_unit(unit_uri).coolant())
  if connector_uri is Some(uri) {
    let connector = client.get_coolant_connector(uri)
    print_coolant("connector", connector.coolant())
    println(
      "  connector flow (L/min): measured=\{sensor_reading_text(connector.flow_liters_per_minute)} | rated=\{field_text(connector.rated_flow_liters_per_minute)}",
    )
    println(
      "  connector pressure ratings (kPa): at rated flow=\{field_text(connector.rated_flow_pressure_kpa)} | rated maximum=\{field_text(connector.rated_pressure_kpa)}",
    )
    println(
      "  connector pressure (kPa): supply=\{sensor_reading_text(connector.supply_pressure_kpa)} | return=\{sensor_reading_text(connector.return_pressure_kpa)} | reported delta=\{sensor_reading_text(connector.delta_pressure_kpa)}",
    )
    println(
      "  connector temperature (°C): supply=\{sensor_reading_text(connector.supply_temperature_celsius)} | return=\{sensor_reading_text(connector.return_temperature_celsius)} | reported delta=\{sensor_reading_text(connector.delta_temperature_celsius)}",
    )
  }
}

///|
fn offline_compute_inventory() -> Unit raise @moonredfish.RedfishError {
  let fixtures : Array[(Json, Array[Json])] = [
    (
      {
        "ProcessorSummary": { "Count": 2, "LogicalProcessorCount": 64 },
        "MemorySummary": {
          "TotalSystemMemoryGiB": 192.5,
          "TotalSystemPersistentMemoryGiB": 32.25,
        },
      },
      [
        { "TotalCores": 32, "TotalEnabledCores": 24 },
        { "TotalCores": 32, "TotalEnabledCores": 8 },
      ],
    ),
    ({ "ProcessorSummary": { "Count": 1 } }, [{ "TotalCores": 16 }]),
  ]
  for index, fixture in fixtures {
    let (system_body, processors) = fixture
    let system_number = index + 1
    let path = "/redfish/v1/Systems/demo-\{system_number}"
    let system = @moonredfish.parse_resource(path, system_body).system_info()
    println("offline synthetic system \{system_number}")
    println(
      "  physical processors=\{field_text(system.processor_count)}, logical processors=\{field_text(system.logical_processor_count)}",
    )
    println(
      "  memory (GiB) volatile=\{field_text(system.total_memory_gib)}, persistent=\{field_text(system.total_persistent_memory_gib)}",
    )
    for index, body in processors {
      let processor_number = index + 1
      let processor = @moonredfish.parse_resource(
        "\{path}/Processors/\{processor_number}",
        body,
      ).processor()
      println(
        "  processor \{processor_number} total cores=\{field_text(processor.total_cores)}, enabled cores=\{field_text(processor.total_enabled_cores)}",
      )
    }
  }
}

///|
fn network_link(uri : String) -> Json {
  { "@odata.id": Json::string(uri) }
}

///|
fn[T] network_items(
  owner : String,
  result : @moonredfish.TypedCollection[T],
) -> Array[T] {
  if result.collection_error() is Some(error) {
    println("  \{owner}: \{error.to_string()}")
  }
  result.items.value().unwrap_or([])
}

///|
async fn offline_network_inventory() -> Unit {
  let rack = "/redfish/v1/Chassis/demo"
  let adapters = rack + "/NetworkAdapters"
  let adapter = adapters + "/1"
  let ports = adapter + "/Ports"
  let interfaces = "/redfish/v1/Systems/demo/EthernetInterfaces"
  let client = @moonredfish.Client::from_inventory(
    Map([
      (rack, { "NetworkAdapters": network_link(adapters) }),
      (adapters, { "Members": [network_link(adapter)] }),
      (adapter, { "Ports": network_link(ports) }),
      (
        ports,
        {
          "Members": [
            network_link(ports + "/1"),
            network_link(ports + "/2"),
            network_link(ports + "/3"),
          ],
        },
      ),
      (
        ports + "/1",
        {
          "LinkStatus": "LinkUp",
          "CurrentSpeedGbps": 2.5,
          "Links": {
            "EthernetInterfaces": [
              network_link(interfaces + "/2"),
              network_link(interfaces + "/unavailable"),
              network_link(interfaces + "/1"),
            ],
          },
        },
      ),
      (
        ports + "/2",
        {
          "LinkStatus": "LinkDown",
          "CurrentSpeedGbps": 0,
          "Links": { "EthernetInterfaces": [network_link(interfaces + "/3")] },
        },
      ),
      (
        ports + "/3",
        {
          "CurrentSpeedGbps": null,
          "Links": { "EthernetInterfaces": [network_link(interfaces + "/4")] },
        },
      ),
      (
        interfaces + "/2",
        {
          "MTUSize": 9000,
          "SpeedMbps": 10000,
          "IPv4Addresses": [{ "Address": "192.0.2.9", "AddressOrigin": "DHCP" }],
          "IPv6Addresses": [
            { "Address": "2001:db8::2", "AddressOrigin": "SLAAC" },
          ],
        },
      ),
      (
        interfaces + "/1",
        {
          "MTUSize": 1500,
          "SpeedMbps": 2500,
          "IPv4Addresses": [
            { "Address": "192.0.2.4", "AddressOrigin": "Static" },
          ],
          "IPv4StaticAddresses": [{ "Address": "198.51.100.1" }],
        },
      ),
      (
        interfaces + "/3",
        {
          "MTUSize": 9000,
          "SpeedMbps": 0,
          "IPv4Addresses": [],
          "IPv6Addresses": [],
        },
      ),
      (interfaces + "/4", { "MTUSize": null }),
    ]),
  )
  let chassis = client.get(rack).chassis_info()
  for adapter in network_items(rack, chassis.network_adapters(client)) {
    for port in network_items(adapter.resource.uri, adapter.ports(client)) {
      println("offline synthetic network port \{port.resource.uri}")
      println(
        "  port link status=\{field_text(port.link_status)}, current speed (Gbps)=\{field_text(port.current_speed_gbps)}",
      )
      let advertised = port.ethernet_interface_links()
      let result = client.get_objects(advertised.value().unwrap_or([]), resource => {
        let ethernet = resource.ethernet_interface()
        (ethernet, ethernet.ipv4_addresses(), ethernet.ipv6_addresses())
      })
      let items = network_items(port.resource.uri, result)
      for item in items {
        let (ethernet, v4, v6) = item
        println(
          "  interface \{ethernet.resource.uri}: MTU (bytes)=\{field_text(ethernet.mtu_size_bytes)}, speed (Mbps)=\{field_text(ethernet.speed_mbps)}",
        )
        for family in [("IPv4", v4), ("IPv6", v6)] {
          let (label, addresses) = family
          println("    \{label} addresses=\{count(addresses)}")
          for addr in addresses.value().unwrap_or([]) {
            println(
              "      \{field_text(addr.address)} origin=\{field_text(addr.address_origin)}",
            )
          }
        }
      }
      println(
        "  advertised interfaces=\{count(advertised)}, read=\{items.length()}, unavailable=\{result.failures.length()}",
      )
    }
  }
}

///|
async fn inventory(client : @moonredfish.Client) -> Unit {
  for system in client.systems() {
    let info = system.system_info()
    let cores = match info.processor_count {
      Missing => "missing"
      Null => "null"
      Value(value) => value.to_string()
    }
    println(
      "system: processor_count=\{cores}, processors=\{count(client.processors(system))}, memory=\{count(client.memory(system))}",
    )
  }
  for chassis in client.chassis() {
    ignore(chassis.chassis_info())
    match client.thermal(chassis) {
      Missing => println("legacy thermal: missing")
      Null => println("legacy thermal: null")
      Value(thermal) =>
        println(
          "legacy thermal: temperatures=\{count(thermal.temperatures)}, fans=\{count(thermal.fans)}",
        )
    }
    match client.power(chassis) {
      Missing => println("legacy power: missing")
      Null => println("legacy power: null")
      Value(power) =>
        println(
          "legacy power: supplies=\{count(power.power_supplies)}, controls=\{count(power.power_control)}",
        )
    }
    println("sensors: \{count(client.sensors(chassis))}")
    match client.thermal_subsystem(chassis) {
      Missing => println("thermal subsystem: missing")
      Null => println("thermal subsystem: null")
      Value(subsystem) =>
        println("modern fans: \{count(client.fans(subsystem))}")
    }
    match client.power_subsystem(chassis) {
      Missing => println("power subsystem: missing")
      Null => println("power subsystem: null")
      Value(subsystem) =>
        println("modern supplies: \{count(client.power_supplies(subsystem))}")
    }
  }
  for manager in client.managers() {
    ignore(manager.manager_info())
  }
}

///|
async fn main {
  let args = @env.args()
  if args.get(1) == Some("--controller-batteries-archive") {
    guard args is [_, _, path, owner] else {
      fail("usage: hardware --controller-batteries-archive ARCHIVE CONTROLLER_KEY")
    }
    let archive = @snapshot_archive.load(path, "controller batteries")
    for line in saved_controller_batteries(archive.resources, owner) {
      println(line)
    }
    return
  }
  if args.get(1) == Some("--pcie-controllers-archive") {
    guard args is [_, _, path, owner] else {
      fail("usage: hardware --pcie-controllers-archive ARCHIVE PCIE_FUNCTION_KEY")
    }
    let archive = @snapshot_archive.load(path, "PCIe function controllers")
    for line in saved_pcie_controllers(archive.resources, owner) {
      println(line)
    }
    return
  }
  if args.length() >= 2 && args[1] == "--outlet-phases-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --outlet-phases-archive ARCHIVE OUTLET_URI")
    }
    offline_outlet_phases(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--circuit-phases-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --circuit-phases-archive ARCHIVE CIRCUIT_URI")
    }
    offline_circuit_phases(path, uri)
    return
  }
  if args is [_, "--sensor-identity-demo"] {
    offline_sensor_identity_demo()
    return
  }
  if args.length() >= 2 && args[1] == "--sensor-reading-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --sensor-reading-archive ARCHIVE SENSOR_URI")
    }
    offline_sensor_reading(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--chassis-power-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --chassis-power-archive ARCHIVE CHASSIS_URI")
    }
    offline_chassis_power(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--environment-power-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --environment-power-archive ARCHIVE METRICS_URI")
    }
    offline_environment_power(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--power-rails-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --power-rails-archive ARCHIVE SUPPLY_URI")
    }
    offline_power_rails(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--power-input-archive" {
    guard args is [_, _, path, form, uri] else {
      fail("usage: hardware --power-input-archive ARCHIVE legacy|modern|phases URI")
    }
    offline_power_input(path, form, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--power-distribution-asset-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --power-distribution-asset-archive ARCHIVE UNIT_URI")
    }
    offline_distribution_asset(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--facility-location-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --facility-location-archive ARCHIVE FACILITY_URI")
    }
    offline_facility_location(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--cooling-loop-asset-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --cooling-loop-asset-archive ARCHIVE LOOP_URI")
    }
    offline_cooling_loop_asset(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--cooling-unit-asset-archive" {
    guard args is [_, _, path, unit_uri] else {
      fail("usage: hardware --cooling-unit-asset-archive ARCHIVE UNIT_URI")
    }
    offline_cooling_unit_asset(path, unit_uri)
    return
  }
  if args.length() >= 2 && args[1] == "--connector-identity-archive" {
    guard args is [_, _, path, connector_uri] else {
      fail("usage: hardware --connector-identity-archive ARCHIVE CONNECTOR_URI")
    }
    offline_connector_identity(path, connector_uri)
    return
  }
  if args.length() >= 2 && args[1] == "--coolant-archive" {
    match args {
      [_, _, path, loop_uri, unit_uri] =>
        offline_coolant(path, loop_uri, unit_uri, None)
      [_, _, path, loop_uri, unit_uri, connector_uri] =>
        offline_coolant(path, loop_uri, unit_uri, Some(connector_uri))
      _ =>
        fail("usage: hardware --coolant-archive ARCHIVE LOOP_URI UNIT_URI [CONNECTOR_URI]")
    }
    return
  }
  if args is [_, "--supermicro-chassis-demo"] {
    synthetic_supermicro_chassis_demo()
    return
  }
  if args is [_, "--controller-identity-demo"] {
    synthetic_controller_identity_demo()
    return
  }
  if args is [_, "--drive-identity-demo"] {
    synthetic_drive_identity_demo()
    return
  }
  if args is [_, "--storage-pool-types-demo"] {
    synthetic_storage_pool_types_demo()
    return
  }
  if args is [_, "--storage-metrics-demo"] {
    synthetic_storage_metrics_demo()
    return
  }
  if args is [_, "--volume-metrics-demo"] {
    synthetic_volume_metrics_demo()
    return
  }
  if args is [_, "--volume-usage-demo"] {
    synthetic_volume_usage_demo()
    return
  }
  if args is [_, "--file-share-quota-demo"] {
    synthetic_file_share_quota_demo()
    return
  }
  if args is [_, "--storage-identifiers-demo"] {
    synthetic_storage_identifiers_demo()
    return
  }
  if args is [_, "--storage-counts-demo"] {
    offline_storage_counts_demo()
    return
  }
  if args is [_, "--drive-physical-demo"] {
    offline_drive_physical_demo()
    return
  }
  if args is [_, "--chassis-parts-demo"] {
    offline_chassis_parts_demo()
    return
  }
  if args.length() >= 2 && args[1] == "--chassis-dimensions-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --chassis-dimensions-archive ARCHIVE CHASSIS_URI")
    }
    offline_chassis_dimensions(path, uri)
    return
  }
  if args is [_, "--leak-detector-asset-demo"] {
    offline_leak_detector_asset_demo()
    return
  }
  if args is [_, "--pump-asset-demo"] {
    offline_pump_asset_demo()
    return
  }
  if args is [_, "--fan-properties-demo"] {
    offline_fan_properties_demo()
    return
  }
  if args is [_, "--battery-identity-demo"] {
    synthetic_battery_identity_demo()
    return
  }
  if args is [_, "--fan-identity-demo"] {
    offline_fan_identity_demo()
    return
  }
  if args.length() >= 2 && args[1] == "--fan-archive" {
    guard args is [_, _, path, uri] else {
      fail("usage: hardware --fan-archive ARCHIVE FAN_URI")
    }
    offline_fan(path, uri)
    return
  }
  if args.length() >= 2 && args[1] == "--thermal-archive" {
    match args {
      [_, _, path, uri] => offline_chassis_thermal(path, uri)
      [_, _, path, uri, "--chassis-only"] =>
        offline_chassis_thermal(path, uri, chassis_only=true)
      _ => fail("usage: hardware --thermal-archive ARCHIVE CHASSIS_URI [--chassis-only]")
    }
    return
  }
  if args.length() == 1 {
    // Safe default: synthetic data only; no network or credentials.
    let thermal = @moonredfish.parse_resource(
      "/redfish/v1/Chassis/demo/Thermal",
      { "Temperatures": [{ "ReadingCelsius": 0 }], "Fans": null },
    ).thermal()
    println(
      "offline synthetic thermal: temperatures=\{count(thermal.temperatures)}, fans=\{count(thermal.fans)}",
    )
    guard thermal.temperatures is Value(temperatures) else {
      fail("missing synthetic data")
    }
    match temperatures[0].reading_celsius {
      Missing => println("temperature: missing")
      Null => println("temperature: null")
      Value(value) => println("temperature: \{value} Celsius")
    }
    offline_compute_inventory()
    offline_network_inventory()
  } else {
    guard args.length() == 2 else {
      fail(
        "usage: hardware [--controller-batteries-archive ARCHIVE CONTROLLER_KEY | --pcie-controllers-archive ARCHIVE PCIE_FUNCTION_KEY | --outlet-phases-archive ARCHIVE OUTLET_URI | --circuit-phases-archive ARCHIVE CIRCUIT_URI | --sensor-identity-demo | --sensor-reading-archive ARCHIVE SENSOR_URI | --chassis-power-archive ARCHIVE CHASSIS_URI | --environment-power-archive ARCHIVE METRICS_URI | --power-rails-archive ARCHIVE SUPPLY_URI | --power-input-archive ARCHIVE legacy|modern|phases URI | --power-distribution-asset-archive ARCHIVE UNIT_URI | --facility-location-archive ARCHIVE FACILITY_URI | --cooling-loop-asset-archive ARCHIVE LOOP_URI | --cooling-unit-asset-archive ARCHIVE UNIT_URI | --connector-identity-archive ARCHIVE CONNECTOR_URI | --battery-identity-demo | --fan-identity-demo | --fan-properties-demo | --pump-asset-demo | --leak-detector-asset-demo | --controller-identity-demo | --drive-identity-demo | --storage-pool-types-demo | --storage-metrics-demo | --volume-metrics-demo | --volume-usage-demo | --file-share-quota-demo | --storage-identifiers-demo | --storage-counts-demo | --drive-physical-demo | --chassis-parts-demo | --supermicro-chassis-demo | --chassis-dimensions-archive ARCHIVE CHASSIS_URI | --fan-archive ARCHIVE FAN_URI | --thermal-archive ARCHIVE CHASSIS_URI [--chassis-only] | --coolant-archive ARCHIVE LOOP_URI UNIT_URI [CONNECTOR_URI] | https://authorized-bmc.example.invalid]",
      )
    }
    let ca_file = @env.get_env_var("REDFISH_CA_FILE")
    let client = @moonredfish.Client::new(args[1], ca_file?)
    match
      (
        @env.get_env_var("REDFISH_USERNAME"),
        @env.get_env_var("REDFISH_PASSWORD"),
      ) {
      (None, None) => inventory(client)
      (Some(username), Some(password)) if !username.is_empty() &&
        !password.is_empty() =>
        client.with_session(username, password, inventory)
      _ =>
        fail(
          "supply both nonempty REDFISH_USERNAME and REDFISH_PASSWORD, or neither",
        )
    }
  }
}
