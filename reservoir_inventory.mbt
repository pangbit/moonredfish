///|
/// Reservoir identity, capacity, and separate measured fluid observations.
pub struct Reservoir {
  resource : Resource
  reservoir_type : Field[String]
  manufacturer : Field[String]
  model : Field[String]
  part_number : Field[String]
  serial_number : Field[String]
  physical_context : Field[String]
  capacity_liters : Field[Double]
  fluid_level_percent : Field[SensorReading]
  fluid_level_status : Field[String]
  internal_pressure_kpa : Field[SensorReading]
  status : Field[Health]
}

///|
/// Reads reported data without deriving fluid volume or following sensor sources.
pub fn Resource::reservoir(self : Resource) -> Reservoir raise RedfishError {
  let json = self.json
  {
    resource: self,
    reservoir_type: read_field(json, "ReservoirType", string_value),
    manufacturer: read_field(json, "Manufacturer", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    physical_context: read_field(json, "PhysicalContext", string_value),
    capacity_liters: read_field(json, "CapacityLiters", number_value),
    fluid_level_percent: read_field(json, "FluidLevelPercent", parse_sensorreading),
    fluid_level_status: read_field(json, "FluidLevelStatus", string_value),
    internal_pressure_kpa: read_field(json, "InternalPressurekPa", parse_sensorreading),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a reservoir at its known URI.
pub async fn Client::get_reservoir(self : Client, path : String) -> Reservoir {
  self.get(path).reservoir()
}

///|
/// Lists only the reservoirs declared by this unit, keeping errors by URI.
pub async fn CoolingUnit::reservoirs(
  self : CoolingUnit,
  client : Client,
) -> TypedCollection[Reservoir] {
  let path = self.resource.link("Reservoirs").unwrap_or("")
  client.get_collection_objects(path, Resource::reservoir)
}

///|
/// Reads the reservoir's declared part catalog without retrieving part images.
pub async fn Reservoir::assembly(
  self : Reservoir,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(self.resource, "Assembly", Resource::assembly)
}

///|
/// Lists only the filters declared by this reservoir.
pub async fn Reservoir::filters(
  self : Reservoir,
  client : Client,
) -> TypedCollection[Filter] {
  client.list_filters(self.resource)
}
