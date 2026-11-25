///|
/// Reported heater inventory and condition. No heater control is performed.
pub struct Heater {
  resource : Resource
  manufacturer : Field[String]
  model : Field[String]
  part_number : Field[String]
  spare_part_number : Field[String]
  serial_number : Field[String]
  physical_context : Field[String]
  hot_pluggable : Field[Bool]
  status : Field[Health]
}

///|
/// Decodes selected heater metadata without asking for links or controls.
pub fn Resource::heater(self : Resource) -> Heater raise RedfishError {
  let json = self.json
  {
    resource: self,
    manufacturer: read_field(json, "Manufacturer", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    spare_part_number: read_field(json, "SparePartNumber", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    physical_context: read_field(json, "PhysicalContext", string_value),
    hot_pluggable: read_field(json, "HotPluggable", bool_value),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a Heater resource at its known URI.
pub async fn Client::get_heater(self : Client, path : String) -> Heater {
  self.get(path).heater()
}

///|
/// Reads the advertised Heaters collection, raising on page or member errors.
pub async fn Client::heaters(
  self : Client,
  subsystem : Resource,
) -> Field[Array[Heater]] {
  match self.linked_members(subsystem, "Heaters") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::heater))
  }
}

///|
/// Lists readable heaters in service order and reports failures by URI.
pub async fn Client::list_heaters(
  self : Client,
  subsystem : Resource,
) -> TypedCollection[Heater] {
  let path = subsystem.link("Heaters").unwrap_or("")
  self.get_collection_objects(path, Resource::heater)
}
