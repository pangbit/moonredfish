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
/// The service location and rack placement reported on an individual resource.
pub struct EquipmentLocation {
  component : ComponentLocation
  location_ordinal_value : Field[Int64]
  rack_offset : Field[Int64]
  rack_offset_units : Field[String]
}

///|
fn parse_equipment_location(location : Json) -> EquipmentLocation raise RedfishError {
  {
    component: parse_component_location(location),
    location_ordinal_value: nested_field(
      location, "PartLocation", "LocationOrdinalValue", model_integer,
    ),
    rack_offset: nested_field(location, "Placement", "RackOffset", model_integer),
    rack_offset_units: nested_field(location, "Placement", "RackOffsetUnits", string_value),
  }
}

///|
/// Reads the service location declared by this cooling unit.
pub fn CoolingUnit::location(
  self : CoolingUnit,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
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
/// Numeric connection coordinates reported by an individual DIMM.
pub struct MemoryLocation {
  socket : Field[Int64]
  memory_controller : Field[Int64]
  channel : Field[Int64]
  slot : Field[Int64]
}

///|
/// Decodes MemoryLocation from this DIMM's saved resource.
pub fn Memory::memory_location(
  self : Memory,
) -> Field[MemoryLocation] raise RedfishError {
  read_field(self.resource.json, "MemoryLocation", value => {
    socket: read_field(value, "Socket", model_integer),
    memory_controller: read_field(value, "MemoryController", model_integer),
    channel: read_field(value, "Channel", model_integer),
    slot: read_field(value, "Slot", model_integer),
  })
}

///|
/// Reads the processor's own service location.
pub fn Processor::location(
  self : Processor,
) -> Field[ComponentLocation] raise RedfishError {
  read_field(self.resource.json, "Location", parse_component_location)
}

///|
/// Reads the service label and location context declared by this facility.
pub fn Facility::location(
  self : Facility,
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
