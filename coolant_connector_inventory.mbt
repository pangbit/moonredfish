///|
/// Reported identity, ratings, and sensor excerpts for this connector.
pub struct CoolantConnector {
  resource : Resource
  connector_type : Field[String]
  cooling_loop_name : Field[String]
  manufacturer : Field[String]
  model : Field[String]
  part_number : Field[String]
  spare_part_number : Field[String]
  serial_number : Field[String]
  flow_liters_per_minute : Field[SensorReading]
  rated_flow_liters_per_minute : Field[Double]
  rated_flow_pressure_kpa : Field[Double]
  rated_pressure_kpa : Field[Double]
  supply_pressure_kpa : Field[SensorReading]
  return_pressure_kpa : Field[SensorReading]
  supply_temperature_celsius : Field[SensorReading]
  return_temperature_celsius : Field[SensorReading]
  delta_temperature_celsius : Field[SensorReading]
  delta_pressure_kpa : Field[SensorReading]
  heat_removed_kw : Field[SensorReading]
  valve_position_percent : Field[SensorReading]
  status : Field[Health]
}

///|
/// Decodes selected observations. Manager and control data remain raw.
pub fn Resource::coolant_connector(
  self : Resource,
) -> CoolantConnector raise RedfishError {
  let json = self.json
  {
    resource: self,
    connector_type: read_field(json, "CoolantConnectorType", string_value),
    cooling_loop_name: read_field(json, "CoolingLoopName", string_value),
    manufacturer: read_field(json, "Manufacturer", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    spare_part_number: read_field(json, "SparePartNumber", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    flow_liters_per_minute: read_field(
      json, "FlowLitersPerMinute", parse_sensorreading,
    ),
    rated_flow_liters_per_minute: read_field(
      json, "RatedFlowLitersPerMinute", number_value,
    ),
    rated_flow_pressure_kpa: read_field(json, "RatedFlowPressurekPa", number_value),
    rated_pressure_kpa: read_field(json, "RatedPressurekPa", number_value),
    supply_pressure_kpa: read_field(
      json, "SupplyPressurekPa", parse_sensorreading,
    ),
    return_pressure_kpa: read_field(
      json, "ReturnPressurekPa", parse_sensorreading,
    ),
    supply_temperature_celsius: read_field(
      json, "SupplyTemperatureCelsius", parse_sensorreading,
    ),
    return_temperature_celsius: read_field(
      json, "ReturnTemperatureCelsius", parse_sensorreading,
    ),
    delta_temperature_celsius: read_field(
      json, "DeltaTemperatureCelsius", parse_sensorreading,
    ),
    delta_pressure_kpa: read_field(
      json, "DeltaPressurekPa", parse_sensorreading,
    ),
    heat_removed_kw: read_field(json, "HeatRemovedkW", parse_sensorreading),
    valve_position_percent: read_field(
      json, "ValvePositionPercent", parse_sensorreading,
    ),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Stock-keeping unit reported by this connector.
pub fn CoolantConnector::sku(self : CoolantConnector) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "SKU", string_value)
}

///|
/// Saved state of this connector's physical identification indicator.
pub fn CoolantConnector::location_indicator_active(
  self : CoolantConnector,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "LocationIndicatorActive", bool_value)
}

///|
/// Reads a connector at its known URI.
pub async fn Client::get_coolant_connector(
  self : Client,
  path : String,
) -> CoolantConnector {
  self.get(path).coolant_connector()
}

///|
/// Reads the advertised connector collection, raising on page or member failures.
pub async fn Client::coolant_connectors(
  self : Client,
  subsystem : Resource,
) -> Field[Array[CoolantConnector]] {
  self.coolant_connector_members(subsystem, "CoolantConnectors")
}

///|
async fn Client::coolant_connector_members(
  self : Client,
  owner : Resource,
  link_name : String,
) -> Field[Array[CoolantConnector]] {
  match self.linked_members(owner, link_name) {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::coolant_connector))
  }
}

///|
/// Lists readable connectors in service order and records failures by URI.
pub async fn Client::list_coolant_connectors(
  self : Client,
  subsystem : Resource,
) -> TypedCollection[CoolantConnector] {
  self.collect_coolant_connectors(subsystem, "CoolantConnectors")
}

///|
async fn Client::collect_coolant_connectors(
  self : Client,
  owner : Resource,
  link_name : String,
) -> TypedCollection[CoolantConnector] {
  let path = owner.link(link_name).unwrap_or("")
  self.get_collection_objects(path, Resource::coolant_connector)
}
