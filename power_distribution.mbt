///|
/// Reported distribution-unit identity, health and rated apparent capacity.
pub struct PowerDistribution {
  resource : Resource
  equipment_type : Field[String]
  manufacturer : Field[String]
  model : Field[String]
  part_number : Field[String]
  serial_number : Field[String]
  firmware_version : Field[String]
  power_capacity_va : Field[UInt64]
  status : Field[Health]
}

///|
/// Decodes reported data without fetching circuits, metrics, outlets or controls.
pub fn Resource::power_distribution(
  self : Resource,
) -> PowerDistribution raise RedfishError {
  let json = self.json
  {
    resource: self,
    equipment_type: read_field(json, "EquipmentType", string_value),
    manufacturer: read_field(json, "Manufacturer", string_value),
    model: read_field(json, "Model", string_value),
    part_number: read_field(json, "PartNumber", string_value),
    serial_number: read_field(json, "SerialNumber", string_value),
    firmware_version: read_field(json, "FirmwareVersion", string_value),
    power_capacity_va: read_field(json, "PowerCapacityVA", model_unsigned),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// The service location and rack placement reported by one distribution unit.
pub struct PowerDistributionLocation {
  component : ComponentLocation
  location_ordinal_value : Field[Int64]
  rack_offset : Field[Int64]
  rack_offset_units : Field[String]
}

///|
/// Reads the inventory tag recorded on this distribution unit.
pub fn PowerDistribution::asset_tag(
  self : PowerDistribution,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "AssetTag", string_value)
}

///|
/// The user-assigned label on this unit. An explicitly unassigned label is empty.
pub fn PowerDistribution::user_label(
  self : PowerDistribution,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "UserLabel", string_value)
}

///|
/// The selected unit's UUID, with its reported spelling.
pub fn PowerDistribution::uuid(
  self : PowerDistribution,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "UUID", string_value)
}

///|
/// The unit's reported production date-time, including its original UTC offset.
pub fn PowerDistribution::production_date(
  self : PowerDistribution,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ProductionDate", string_value)
}

///|
/// The vendor's hardware version for this distribution unit.
pub fn PowerDistribution::hardware_version(
  self : PowerDistribution,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "Version", string_value)
}

///|
/// Reads this unit's saved physical location without navigating to related assets.
pub fn PowerDistribution::location(
  self : PowerDistribution,
) -> Field[PowerDistributionLocation] raise RedfishError {
  read_field(self.resource.json, "Location", location => {
    component: parse_component_location(location),
    location_ordinal_value: nested_field(
      location, "PartLocation", "LocationOrdinalValue", model_integer,
    ),
    rack_offset: nested_field(location, "Placement", "RackOffset", model_integer),
    rack_offset_units: nested_field(location, "Placement", "RackOffsetUnits", string_value),
  })
}

///|
/// Reads a power distribution resource at an already-known URI.
pub async fn Client::get_power_distribution(
  self : Client,
  path : String,
) -> PowerDistribution {
  self.get(path).power_distribution()
}

///|
async fn collect_power_distribution(
  client : Client,
  collection : Field[String],
) -> TypedCollection[PowerDistribution] {
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(
    collection.value().unwrap_or(""),
    Resource::power_distribution,
  )
}

///|
/// Lists only the advertised rack-level power distribution units.
pub async fn PowerEquipment::rack_pdus(
  self : PowerEquipment,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  collect_power_distribution(client, self.rack_pdus_uri)
}

///|
/// Lists only the advertised floor-level power distribution units.
pub async fn PowerEquipment::floor_pdus(
  self : PowerEquipment,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  collect_power_distribution(client, self.floor_pdus_uri)
}

///|
/// Lists only the advertised electrical buses.
pub async fn PowerEquipment::electrical_buses(
  self : PowerEquipment,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  collect_power_distribution(client, self.electrical_buses_uri)
}

///|
/// Lists only the advertised power shelves.
pub async fn PowerEquipment::power_shelves(
  self : PowerEquipment,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  collect_power_distribution(client, self.power_shelves_uri)
}

///|
/// Lists the advertised switchgear without operations.
pub async fn PowerEquipment::switchgear(
  self : PowerEquipment,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  collect_power_distribution(client, self.switchgear_uri)
}

///|
/// Lists the advertised transfer switches without reading or changing controls.
pub async fn PowerEquipment::transfer_switches(
  self : PowerEquipment,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  collect_power_distribution(client, self.transfer_switches_uri)
}
