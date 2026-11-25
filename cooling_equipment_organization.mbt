///|
/// Returns only the facility explicitly declared as containing this cooling unit.
pub fn CoolingUnit::containing_facility_uri(
  self : CoolingUnit,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "Facility", link_uri)
}

///|
/// Reads the declared facility without opening the unit's chassis or components.
pub async fn CoolingUnit::containing_facility(
  self : CoolingUnit,
  client : Client,
) -> Field[Facility] {
  match self.containing_facility_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_facility(uri))
  }
}

///|
/// Returns the cooling unit's own managing peers, rather than its facility's.
pub fn CoolingUnit::managing_manager_uris(
  self : CoolingUnit,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagedBy")
}

///|
/// Reads only the unit's directly declared managing peers.
pub async fn CoolingUnit::managing_managers(
  self : CoolingUnit,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.managing_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}

///|
/// Returns the cooling loop's separately declared managing peers.
pub fn CoolingLoop::managing_manager_uris(
  self : CoolingLoop,
) -> Field[Array[String]] raise RedfishError {
  manager_inventory_link_uris(self.resource, "ManagedBy")
}

///|
/// Reads only the loop's directly declared managing peers.
pub async fn CoolingLoop::managing_managers(
  self : CoolingLoop,
  client : Client,
) -> TypedCollection[ManagerInfo] {
  client.get_objects(
    self.managing_manager_uris().value().unwrap_or([]),
    Resource::manager_info,
  )
}
