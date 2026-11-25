///|
/// Reported charge, energy and electrical measurements for one battery.
pub struct BatteryMetrics {
  resource : Resource
  charge_percent : Field[SensorReading]
  stored_charge_amp_hours : Field[SensorReading]
  stored_energy_watt_hours : Field[SensorReading]
  cell_voltages_volts : Field[Array[SensorReading]]
  cell_voltages_count : Field[Int32]
  input_current_amps : Field[SensorReading]
  input_voltage_volts : Field[SensorReading]
  output_current_amps : Field[Array[SensorReading]]
  output_current_count : Field[Int32]
  output_voltages_volts : Field[Array[SensorReading]]
  output_voltages_count : Field[Int32]
  temperature_celsius : Field[SensorReading]
  discharge_cycles : Field[Double]
  c_rate : Field[Double]
  e_rate : Field[Double]
  status : Field[Health]
}

///|
/// Decodes reported measurements without estimating charge, capacity or rates.
pub fn Resource::battery_metrics(
  self : Resource,
) -> BatteryMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    charge_percent: read_field(json, "ChargePercent", parse_sensorreading),
    stored_charge_amp_hours: read_field(
      json, "StoredChargeAmpHours", parse_sensorreading,
    ),
    stored_energy_watt_hours: read_field(
      json, "StoredEnergyWattHours", parse_sensorreading,
    ),
    cell_voltages_volts: read_array(json, "CellVoltages", parse_sensorreading),
    cell_voltages_count: read_field(
      json, "CellVoltages@odata.count", count_value,
    ),
    input_current_amps: read_field(
      json, "InputCurrentAmps", parse_sensorreading,
    ),
    input_voltage_volts: read_field(json, "InputVoltage", parse_sensorreading),
    output_current_amps: read_array(
      json, "OutputCurrentAmps", parse_sensorreading,
    ),
    output_current_count: read_field(
      json, "OutputCurrentAmps@odata.count", count_value,
    ),
    output_voltages_volts: read_array(
      json, "OutputVoltages", parse_sensorreading,
    ),
    output_voltages_count: read_field(
      json, "OutputVoltages@odata.count", count_value,
    ),
    temperature_celsius: read_field(
      json, "TemperatureCelsius", parse_sensorreading,
    ),
    discharge_cycles: read_field(json, "DischargeCycles", number_value),
    c_rate: read_field(json, "CRate", number_value),
    e_rate: read_field(json, "ERate", number_value),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a BatteryMetrics resource at its known URI.
pub async fn Client::get_battery_metrics(
  self : Client,
  path : String,
) -> BatteryMetrics {
  self.get(path).battery_metrics()
}

///|
/// Reads only the metrics advertised by this battery.
pub async fn Battery::metrics(
  self : Battery,
  client : Client,
) -> Field[BatteryMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::battery_metrics,
  )
}
