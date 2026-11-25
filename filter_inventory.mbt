///|
/// Reported cooling filter metadata and readings without estimating service life.
pub struct Filter {
  resource : Resource
  manufacturer : Field[String]
  model : Field[String]
  part_number : Field[String]
  spare_part_number : Field[String]
  serial_number : Field[String]
  physical_context : Field[String]
  service_hours : Field[Double]
  rated_service_hours : Field[Double]
  serviced_date : Field[String]
  delta_liquid_pressure_kpa : Field[SensorReading]
  replaceable : Field[Bool]
  hot_pluggable : Field[Bool]
  status : Field[Health]
}

///|
/// Decodes the advertised cooling filter without fetching sensor sources.
pub fn Resource::filter(self : Resource) -> Filter raise RedfishError {
  let json = self.json
  {
    resource: self,
    manufacturer: read_field(json, "Manufacturer", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    spare_part_number: read_field(json, "SparePartNumber", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    physical_context: read_field(json, "PhysicalContext", string_value),
    service_hours: read_field(json, "ServiceHours", number_value),
    rated_service_hours: read_field(json, "RatedServiceHours", number_value),
    serviced_date: read_field(json, "ServicedDate", string_value),
    delta_liquid_pressure_kpa: read_field(
      json, "DeltaLiquidPressurekPa", parse_sensorreading,
    ),
    replaceable: read_field(json, "Replaceable", bool_value),
    hot_pluggable: read_field(json, "HotPluggable", bool_value),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a known filter URI, with no implicit sensor or assembly request.
pub async fn Client::get_filter(self : Client, path : String) -> Filter {
  self.get(path).filter()
}

///|
/// Reads the explicitly advertised filters and raises on a page or member error.
pub async fn Client::filters(
  self : Client,
  subsystem : Resource,
) -> Field[Array[Filter]] {
  match self.linked_members(subsystem, "Filters") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::filter))
  }
}

///|
/// Lists readable filters in service order and records failures by URI.
pub async fn Client::list_filters(
  self : Client,
  subsystem : Resource,
) -> TypedCollection[Filter] {
  let path = subsystem.link("Filters").unwrap_or("")
  self.get_collection_objects(path, Resource::filter)
}
