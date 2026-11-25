///|
/// Reported cooling loop identity, rated values, and coolant observations.
pub struct CoolingLoop {
  resource : Resource
  loop_type : Field[String]
  supply_equipment_names : Field[Array[String]]
  consuming_equipment_names : Field[Array[String]]
  coolant_level_percent : Field[SensorReading]
  coolant_level_status : Field[String]
  coolant_quality : Field[String]
  rated_flow_liters_per_minute : Field[Double]
  rated_pressure_kpa : Field[Double]
  status : Field[Health]
}

///|
/// Decodes a loop without following equipment names, sensor or manager sources.
pub fn Resource::cooling_loop(
  self : Resource,
) -> CoolingLoop raise RedfishError {
  let json = self.json
  {
    resource: self,
    loop_type: read_field(json, "CoolingLoopType", string_value),
    supply_equipment_names: read_array(
      json, "SupplyEquipmentNames", string_value,
    ),
    consuming_equipment_names: read_array(
      json, "ConsumingEquipmentNames", string_value,
    ),
    coolant_level_percent: read_field(
      json, "CoolantLevelPercent", parse_sensorreading,
    ),
    coolant_level_status: read_field(json, "CoolantLevelStatus", string_value),
    coolant_quality: read_field(json, "CoolantQuality", string_value),
    rated_flow_liters_per_minute: read_field(
      json, "RatedFlowLitersPerMinute", number_value,
    ),
    rated_pressure_kpa: read_field(json, "RatedPressurekPa", number_value),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a cooling loop at its known URI.
pub async fn Client::get_cooling_loop(
  self : Client,
  path : String,
) -> CoolingLoop {
  self.get(path).cooling_loop()
}

///|
/// Reads the declared cooling loops, raising on page or member errors.
pub async fn Client::cooling_loops(
  self : Client,
  equipment : Resource,
) -> Field[Array[CoolingLoop]] {
  match self.linked_members(equipment, "CoolingLoops") {
    Missing => Missing
    Null => Null
    Value(items) => Value(items.map(Resource::cooling_loop))
  }
}

///|
/// Lists readable cooling loops in service order with URI-keyed failures.
pub async fn ThermalEquipment::cooling_loops(
  self : ThermalEquipment,
  client : Client,
) -> TypedCollection[CoolingLoop] {
  let path = self.resource.link("CoolingLoops").unwrap_or("")
  client.get_collection_objects(path, Resource::cooling_loop)
}

///|
/// Reads only the declared primary connectors, raising on any collection error.
pub async fn Client::primary_coolant_connectors(
  self : Client,
  cooling_loop : Resource,
) -> Field[Array[CoolantConnector]] {
  self.coolant_connector_members(cooling_loop, "PrimaryCoolantConnectors")
}

///|
/// Reads only the declared secondary connectors, raising on any collection error.
pub async fn Client::secondary_coolant_connectors(
  self : Client,
  cooling_loop : Resource,
) -> Field[Array[CoolantConnector]] {
  self.coolant_connector_members(cooling_loop, "SecondaryCoolantConnectors")
}

///|
/// Lists all readable primary connectors and retains per-URI errors.
pub async fn CoolingLoop::primary_coolant_connectors(
  self : CoolingLoop,
  client : Client,
) -> TypedCollection[CoolantConnector] {
  client.collect_coolant_connectors(self.resource, "PrimaryCoolantConnectors")
}

///|
/// Lists all readable secondary connectors independently of the primary side.
pub async fn CoolingLoop::secondary_coolant_connectors(
  self : CoolingLoop,
  client : Client,
) -> TypedCollection[CoolantConnector] {
  client.collect_coolant_connectors(self.resource, "SecondaryCoolantConnectors")
}
