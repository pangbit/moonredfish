///|
/// The service label and part location context reported by the component itself.
pub struct ComponentLocation {
  service_label : Field[String]
  part_location_context : Field[String]
}

///|
fn parse_component_location(
  location : Json,
) -> ComponentLocation raise RedfishError {
  {
    service_label: part_location_service_label(location),
    part_location_context: read_field(
      location, "PartLocationContext", string_value,
    ),
  }
}

///|
/// Reads the location on this standalone or embedded power supply.
pub fn PowerSupply::location(
  self : PowerSupply,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.json, "Location", parse_component_location)
}

///|
/// Reads the location on this standalone or embedded fan.
pub fn Fan::location(self : Fan) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.json, "Location", parse_component_location)
}

///|
/// Reads the DIMM's own service location.
pub fn Memory::location(
  self : Memory,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
}

///|
/// Reads the processor's own service location.
pub fn Processor::location(
  self : Processor,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
}

///|
/// Reads the service location reported by this chassis.
pub fn ChassisInfo::location(
  self : ChassisInfo,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
}

///|
/// Reads the adapter's own service location.
pub fn NetworkAdapter::location(
  self : NetworkAdapter,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
}

///|
/// Reads the service location reported by this sensor.
pub fn Sensor::location(
  self : Sensor,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
}

///|
/// Reads the service location reported by this manager.
pub fn ManagerInfo::location(
  self : ManagerInfo,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
}
