///|
/// Reported backup energy storage. Actual capacity and rated capacity are distinct.
pub struct Battery {
  resource : Resource
  chemistry_type : Field[String]
  energy_storage_type : Field[String]
  charge_state : Field[String]
  capacity_actual_amp_hours : Field[Double]
  capacity_actual_watt_hours : Field[Double]
  capacity_rated_amp_hours : Field[Double]
  capacity_rated_watt_hours : Field[Double]
  nominal_output_voltage_volts : Field[Double]
  max_charge_rate_amps : Field[Double]
  max_charge_voltage_volts : Field[Double]
  max_discharge_rate_amps : Field[Double]
  state_of_health_percent : Field[SensorReading]
  status : Field[Health]
}

///|
/// Decodes selected inventory fields without querying battery telemetry or actions.
pub fn Resource::battery(self : Resource) -> Battery raise RedfishError {
  let json = self.json
  {
    resource: self,
    chemistry_type: read_field(json, "BatteryChemistryType", string_value),
    energy_storage_type: read_field(json, "EnergyStorageType", string_value),
    charge_state: read_field(json, "ChargeState", string_value),
    capacity_actual_amp_hours: read_field(
      json, "CapacityActualAmpHours", number_value,
    ),
    capacity_actual_watt_hours: read_field(
      json, "CapacityActualWattHours", number_value,
    ),
    capacity_rated_amp_hours: read_field(
      json, "CapacityRatedAmpHours", number_value,
    ),
    capacity_rated_watt_hours: read_field(
      json, "CapacityRatedWattHours", number_value,
    ),
    nominal_output_voltage_volts: read_field(
      json, "NominalOutputVoltage", number_value,
    ),
    max_charge_rate_amps: read_field(json, "MaxChargeRateAmps", number_value),
    max_charge_voltage_volts: read_field(json, "MaxChargeVoltage", number_value),
    max_discharge_rate_amps: read_field(
      json, "MaxDischargeRateAmps", number_value,
    ),
    state_of_health_percent: read_field(
      json, "StateOfHealthPercent", parse_sensorreading,
    ),
    status: read_field(json, "Status", parse_health),
  }
}

///|
pub fn Battery::manufacturer(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Manufacturer", string_value)
}

///|
pub fn Battery::model(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Model", string_value)
}

///|
pub fn Battery::part_number(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PartNumber", string_value)
}

///|
pub fn Battery::spare_part_number(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SparePartNumber", string_value)
}

///|
pub fn Battery::serial_number(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SerialNumber", string_value)
}

///|
/// Date of manufacture as reported, including the original time zone.
pub fn Battery::production_date(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ProductionDate", string_value)
}

///|
/// Date this battery entered active service, as reported.
pub fn Battery::serviced_date(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ServicedDate", string_value)
}

///|
/// Hardware version reported by the battery.
pub fn Battery::hardware_version(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Version", string_value)
}

///|
/// Firmware version reported by the battery.
pub fn Battery::firmware_version(self : Battery) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "FirmwareVersion", string_value)
}

///|
/// Service label and placement from this battery's saved Location object.
pub fn Battery::location(self : Battery) -> Field[EquipmentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_equipment_location)
}

///|
/// State of the location indicator reported by this battery.
pub fn Battery::location_indicator_active(self : Battery) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "LocationIndicatorActive", bool_value)
}

///|
/// Hot-plug capability reported by this battery.
pub fn Battery::hot_pluggable(self : Battery) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "HotPluggable", bool_value)
}

///|
/// Independent replacement capability reported by this battery.
pub fn Battery::replaceable(self : Battery) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "Replaceable", bool_value)
}

///|
/// Reads a Battery resource at its known URI.
pub async fn Client::get_battery(self : Client, path : String) -> Battery {
  self.get(path).battery()
}

///|
/// Reads the declared Batteries collection and raises on a page or member failure.
pub async fn Client::batteries(
  self : Client,
  subsystem : Resource,
) -> Field[Array[Battery]] {
  match self.linked_members(subsystem, "Batteries") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::battery))
  }
}

///|
/// Lists readable batteries in declaration order and attributes errors by URI.
pub async fn Client::list_batteries(
  self : Client,
  subsystem : Resource,
) -> TypedCollection[Battery] {
  let path = subsystem.link("Batteries").unwrap_or("")
  self.get_collection_objects(path, Resource::battery)
}
