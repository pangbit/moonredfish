///|
/// Observations and reported configuration from an individual leak detector.
pub struct LeakDetector {
  resource : Resource
  detector_state : Field[String]
  detector_type : Field[String]
  enabled : Field[Bool]
  manufacturer : Field[String]
  model : Field[String]
  part_number : Field[String]
  sku : Field[String]
  spare_part_number : Field[String]
  serial_number : Field[String]
  physical_context : Field[String]
  physical_sub_context : Field[String]
  current_amps : Field[SensorReading]
  voltage_volts : Field[SensorReading]
  sensing_interval_reported : Field[Double]
  status : Field[Health]
}

///|
/// Decodes selected measurements and reported state without fetching other resources.
pub fn Resource::leak_detector(
  self : Resource,
) -> LeakDetector raise RedfishError {
  let json = self.json
  {
    resource: self,
    detector_state: read_field(json, "DetectorState", string_value),
    detector_type: read_field(json, "LeakDetectorType", string_value),
    enabled: read_field(json, "Enabled", bool_value),
    manufacturer: read_field(json, "Manufacturer", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    sku: read_field(json, "SKU", string_value),
    spare_part_number: read_field(json, "SparePartNumber", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    physical_context: read_field(json, "PhysicalContext", string_value),
    physical_sub_context: read_field(json, "PhysicalSubContext", string_value),
    current_amps: read_field(json, "CurrentAmps", parse_sensorreading),
    voltage_volts: read_field(json, "Voltage", parse_sensorreading),
    sensing_interval_reported: read_field(
      json, "SensingFrequency", number_value,
    ),
    status: read_field(json, "Status", parse_health),
  }
}

///|
pub fn LeakDetector::user_label(self : LeakDetector) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "UserLabel", string_value)
}

///|
/// Service location and placement reported on this detector.
pub fn LeakDetector::location(
  self : LeakDetector,
) -> Field[EquipmentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_equipment_location)
}

///|
/// Reaction configured for a warning-level leak, as named in this report.
pub fn LeakDetector::warning_reaction_type(
  self : LeakDetector,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "WarningReactionType", string_value)
}

///|
/// Reaction configured for a critical-level leak, as named in this report.
pub fn LeakDetector::critical_reaction_type(
  self : LeakDetector,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "CriticalReactionType", string_value)
}

///|
/// Configured delay in seconds reported by this detector.
pub fn LeakDetector::reaction_delay_seconds(
  self : LeakDetector,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "ReactionDelaySeconds", model_integer)
}

///|
/// Reads a leak detector resource at its known URI.
pub async fn Client::get_leak_detector(
  self : Client,
  path : String,
) -> LeakDetector {
  self.get(path).leak_detector()
}

///|
/// Reads the modern Chassis.LeakDetectors collection and raises on failures.
pub async fn Client::leak_detectors(
  self : Client,
  chassis : Resource,
) -> Field[Array[LeakDetector]] {
  match self.linked_members(chassis, "LeakDetectors") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::leak_detector))
  }
}

///|
/// Lists readable, explicitly advertised detectors and per-URI failures.
/// Does not fall back to the deprecated LeakDetection.LeakDetectors path.
pub async fn ChassisInfo::leak_detectors(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[LeakDetector] {
  let path = self.resource.link("LeakDetectors").unwrap_or("")
  client.get_collection_objects(path, Resource::leak_detector)
}
