///|
/// Reported cooling pump identity and measurements, not its configured speed.
pub struct Pump {
  resource : Resource
  manufacturer : Field[String]
  model : Field[String]
  part_number : Field[String]
  spare_part_number : Field[String]
  serial_number : Field[String]
  physical_context : Field[String]
  pump_type : Field[String]
  firmware_version : Field[String]
  service_hours : Field[Double]
  inlet_pressure_kpa : Field[SensorReading]
  speed_percent : Field[SensorReading]
  status : Field[Health]
}

///|
/// Reads measurements without requesting sensor or control resources.
pub fn Resource::pump(self : Resource) -> Pump raise RedfishError {
  let json = self.json
  {
    resource: self,
    manufacturer: read_field(json, "Manufacturer", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    spare_part_number: read_field(json, "SparePartNumber", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    physical_context: read_field(json, "PhysicalContext", string_value),
    pump_type: read_field(json, "PumpType", string_value),
    firmware_version: read_field(json, "FirmwareVersion", string_value),
    service_hours: read_field(json, "ServiceHours", number_value),
    inlet_pressure_kpa: read_field(
      json, "InletPressurekPa", parse_sensorreading,
    ),
    speed_percent: read_field(json, "PumpSpeedPercent", parse_sensorreading),
    status: read_field(json, "Status", parse_health),
  }
}

///|
pub fn Pump::asset_tag(self : Pump) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "AssetTag", string_value)
}

///|
pub fn Pump::user_label(self : Pump) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "UserLabel", string_value)
}

///|
/// Production timestamp as reported, including its original offset.
pub fn Pump::production_date(self : Pump) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ProductionDate", string_value)
}

///|
/// Hardware revision reported in Version.
pub fn Pump::hardware_version(self : Pump) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Version", string_value)
}

///|
/// State of the location indicator in this pump's saved report.
pub fn Pump::location_indicator_active(self : Pump) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "LocationIndicatorActive", bool_value)
}

///|
/// Service location and placement from this pump's saved resource.
pub fn Pump::location(self : Pump) -> Field[EquipmentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_equipment_location)
}

///|
/// Reads a cooling pump at its known URI.
pub async fn Client::get_pump(self : Client, path : String) -> Pump {
  self.get(path).pump()
}

///|
/// Reads the explicitly advertised pumps and raises on a page or member error.
pub async fn Client::pumps(
  self : Client,
  subsystem : Resource,
) -> Field[Array[Pump]] {
  match self.linked_members(subsystem, "Pumps") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::pump))
  }
}

///|
/// Lists readable pumps in service order and records failures by URI.
pub async fn Client::list_pumps(
  self : Client,
  subsystem : Resource,
) -> TypedCollection[Pump] {
  let path = subsystem.link("Pumps").unwrap_or("")
  self.get_collection_objects(path, Resource::pump)
}

///|
/// Reads a separately reported RPM sample; does not convert the percentage.
pub fn Pump::speed_rpm(self : Pump) -> Field[Double] raise RedfishError {
  match self.speed_percent {
    Missing => Missing
    Null => Null
    Value(excerpt) => read_field(excerpt.json, "SpeedRPM", number_value)
  }
}
