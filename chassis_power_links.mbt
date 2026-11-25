///|
/// Returns the directly declared chassis-contained distribution unit.
pub fn ChassisInfo::power_distribution_uri(
  self : ChassisInfo,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "PowerDistribution", link_uri)
}

///|
/// Reads the contained distribution unit without navigating its circuits or outlets.
pub async fn ChassisInfo::power_distribution(
  self : ChassisInfo,
  client : Client,
) -> Field[PowerDistribution] {
  match self.power_distribution_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_power_distribution(uri))
  }
}

///|
/// Returns the outlets this chassis explicitly declares as supplying it.
pub fn ChassisInfo::power_outlet_uris(
  self : ChassisInfo,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "PowerOutlets", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only those supplying outlet summaries; no power operation is performed.
pub async fn ChassisInfo::power_outlets(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[Outlet] {
  client.get_objects(
    self.power_outlet_uris().value().unwrap_or([]),
    Resource::outlet,
  )
}
