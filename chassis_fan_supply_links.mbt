///|
/// Returns directly declared modern Fan links, not a subsystem or legacy array.
pub fn ChassisInfo::fan_uris(
  self : ChassisInfo,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "Fans", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only the modern Fans explicitly declared by this chassis.
pub async fn ChassisInfo::fans(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[Fan] {
  client.get_objects(self.fan_uris().value().unwrap_or([]), Resource::fan)
}

///|
/// Returns directly declared supplying PowerSupply links.
pub fn ChassisInfo::power_supply_uris(
  self : ChassisInfo,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "PowerSupplies", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads the supplying PowerSupply summaries, without subsystem or parent fallback.
pub async fn ChassisInfo::power_supplies(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[PowerSupply] {
  client.get_objects(
    self.power_supply_uris().value().unwrap_or([]),
    Resource::power_supply,
  )
}
