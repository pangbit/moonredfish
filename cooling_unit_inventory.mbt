///|
/// Reported cooling unit identity, ratings, and health.
pub struct CoolingUnit {
  resource : Resource
  asset_tag : Field[String]
  equipment_type : Field[String]
  manufacturer : Field[String]
  model : Field[String]
  part_number : Field[String]
  serial_number : Field[String]
  firmware_version : Field[String]
  cooling_capacity_watts : Field[Int64]
  rated_thermal_loss_to_air_watts : Field[Int64]
  status : Field[Health]
}

///|
/// Decodes a CoolingUnit without inferring equipment type or following links.
pub fn Resource::cooling_unit(self : Resource) -> CoolingUnit raise RedfishError {
  let json = self.json
  {
    resource: self,
    asset_tag: read_field(json, "AssetTag", string_value),
    equipment_type: read_field(json, "EquipmentType", string_value),
    manufacturer: read_field(json, "Manufacturer", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    firmware_version: read_field(json, "FirmwareVersion", string_value),
    cooling_capacity_watts: read_field(json, "CoolingCapacityWatts", model_integer),
    rated_thermal_loss_to_air_watts: read_field(
      json, "RatedThermalLossToAirWatts", model_integer,
    ),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// The unit's production date-time as reported, including its fractional seconds and offset.
pub fn CoolingUnit::production_date(self : CoolingUnit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ProductionDate", string_value)
}

///|
/// Hardware revision assigned to this unit by its vendor or supplier.
pub fn CoolingUnit::hardware_version(self : CoolingUnit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Version", string_value)
}

///|
/// User-assigned label reported by this unit, including an explicitly empty label.
pub fn CoolingUnit::user_label(self : CoolingUnit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "UserLabel", string_value)
}

///|
/// Reads a CoolingUnit at an already-known URI.
pub async fn Client::get_cooling_unit(self : Client, path : String) -> CoolingUnit {
  self.get(path).cooling_unit()
}

///|
async fn ThermalEquipment::collect_cooling_units(
  self : ThermalEquipment,
  client : Client,
  property : String,
) -> TypedCollection[CoolingUnit] {
  let path = self.resource.link(property).unwrap_or("")
  client.get_collection_objects(path, Resource::cooling_unit)
}

///|
/// Lists only the coolant distribution units declared by this equipment.
pub async fn ThermalEquipment::cdus(
  self : ThermalEquipment,
  client : Client,
) -> TypedCollection[CoolingUnit] {
  self.collect_cooling_units(client, "CDUs")
}

///|
/// Lists only the heat exchangers declared by this equipment.
pub async fn ThermalEquipment::heat_exchangers(
  self : ThermalEquipment,
  client : Client,
) -> TypedCollection[CoolingUnit] {
  self.collect_cooling_units(client, "HeatExchangers")
}

///|
/// Lists only the immersion units declared by this equipment.
pub async fn ThermalEquipment::immersion_units(
  self : ThermalEquipment,
  client : Client,
) -> TypedCollection[CoolingUnit] {
  self.collect_cooling_units(client, "ImmersionUnits")
}

///|
/// Lists only the reservoir and pumping units declared by this equipment.
pub async fn ThermalEquipment::rpus(
  self : ThermalEquipment,
  client : Client,
) -> TypedCollection[CoolingUnit] {
  self.collect_cooling_units(client, "RPUs")
}

///|
/// Reads the unit's explicit assembly catalog without fetching binary data.
pub async fn CoolingUnit::assembly(
  self : CoolingUnit,
  client : Client,
) -> Field[Assembly] {
  client.linked_inventory_singleton(self.resource, "Assembly", Resource::assembly)
}

///|
/// Reads the unit's own environment observations, not chassis measurements.
pub async fn CoolingUnit::environment_metrics(
  self : CoolingUnit,
  client : Client,
) -> Field[EnvironmentMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "EnvironmentMetrics",
    Resource::environment_metrics,
  )
}

///|
/// Reads the leak detection summary explicitly reported by the unit.
pub async fn CoolingUnit::leak_detection(
  self : CoolingUnit,
  client : Client,
) -> Field[LeakDetection] {
  client.linked_inventory_singleton(
    self.resource,
    "LeakDetection",
    Resource::leak_detection,
  )
}

///|
/// Lists the filters declared by this cooling unit.
pub async fn CoolingUnit::filters(
  self : CoolingUnit,
  client : Client,
) -> TypedCollection[Filter] {
  client.list_filters(self.resource)
}

///|
/// Lists the pumps declared by this cooling unit.
pub async fn CoolingUnit::pumps(
  self : CoolingUnit,
  client : Client,
) -> TypedCollection[Pump] {
  client.list_pumps(self.resource)
}

///|
/// Lists only this unit's primary coolant connector collection.
pub async fn CoolingUnit::primary_coolant_connectors(
  self : CoolingUnit,
  client : Client,
) -> TypedCollection[CoolantConnector] {
  client.collect_coolant_connectors(self.resource, "PrimaryCoolantConnectors")
}

///|
/// Lists only this unit's secondary coolant connector collection.
pub async fn CoolingUnit::secondary_coolant_connectors(
  self : CoolingUnit,
  client : Client,
) -> TypedCollection[CoolantConnector] {
  client.collect_coolant_connectors(self.resource, "SecondaryCoolantConnectors")
}
