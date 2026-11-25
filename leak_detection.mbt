///|
/// Reported detector metadata embedded in a leak detection group.
pub struct LeakDetectorObservation {
  json : Json
  state : Field[String]
  device_name : Field[String]
  physical_context : Field[String]
  physical_sub_context : Field[String]
  data_source_uri : Field[String]
}

///|
/// Reported group condition, humidity and ordered detector observations.
pub struct LeakDetectorGroup {
  group_name : Field[String]
  detectors : Field[Array[LeakDetectorObservation]]
  reported_detector_count : Field[Int32]
  humidity_percent : Field[SensorReading]
  status : Field[Health]
}

///|
/// Leak detection summary, without inferring conditions from member states.
pub struct LeakDetection {
  resource : Resource
  groups : Field[Array[LeakDetectorGroup]]
  status : Field[Health]
}

///|
fn parse_leak_detector_observation(
  json : Json,
) -> LeakDetectorObservation raise RedfishError {
  {
    json,
    state: read_field(json, "DetectorState", string_value),
    device_name: read_field(json, "DeviceName", string_value),
    physical_context: read_field(json, "PhysicalContext", string_value),
    physical_sub_context: read_field(json, "PhysicalSubContext", string_value),
    data_source_uri: read_field(json, "DataSourceUri", string_value),
  }
}

///|
fn parse_leak_detector_group(
  json : Json,
) -> LeakDetectorGroup raise RedfishError {
  {
    group_name: read_field(json, "GroupName", string_value),
    detectors: read_array(json, "Detectors", parse_leak_detector_observation),
    reported_detector_count: read_field(
      json, "Detectors@odata.count", count_value,
    ),
    humidity_percent: read_field(json, "HumidityPercent", parse_sensorreading),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Decodes the reported groups and status, without following excerpt sources.
pub fn Resource::leak_detection(
  self : Resource,
) -> LeakDetection raise RedfishError {
  {
    resource: self,
    groups: read_array(
      self.json,
      "LeakDetectorGroups",
      parse_leak_detector_group,
    ),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads a LeakDetection resource at a known URI.
pub async fn Client::get_leak_detection(
  self : Client,
  path : String,
) -> LeakDetection {
  self.get(path).leak_detection()
}

///|
/// Reads only the summary explicitly advertised by the thermal subsystem.
pub async fn Client::leak_detection(
  self : Client,
  subsystem : Resource,
) -> Field[LeakDetection] {
  self.linked_inventory_singleton(
    subsystem,
    "LeakDetection",
    Resource::leak_detection,
  )
}
