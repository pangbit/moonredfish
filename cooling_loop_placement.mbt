///|
/// Returns the cooling loops connected to this chassis, not containers.
pub fn ChassisInfo::connected_cooling_loop_uris(
  self : ChassisInfo,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "ConnectedCoolingLoops", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only the chassis's directly connected loop summaries.
pub async fn ChassisInfo::connected_cooling_loops(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[CoolingLoop] {
  client.get_objects(
    self.connected_cooling_loop_uris().value().unwrap_or([]),
    Resource::cooling_loop,
  )
}

///|
/// Returns the loop's own declared enclosing chassis, if any.
pub fn CoolingLoop::containing_chassis_uri(
  self : CoolingLoop,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "Chassis", link_uri)
}

///|
/// Reads the declared physical chassis without inferring chassis connectivity.
pub async fn CoolingLoop::containing_chassis(
  self : CoolingLoop,
  client : Client,
) -> Field[ChassisInfo] {
  match self.containing_chassis_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get(uri).chassis_info())
  }
}

///|
/// Returns the loop's separately declared physical facility.
pub fn CoolingLoop::containing_facility_uri(
  self : CoolingLoop,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "Facility", link_uri)
}

///|
/// Reads the declared physical facility without probing the chassis or equipment.
pub async fn CoolingLoop::containing_facility(
  self : CoolingLoop,
  client : Client,
) -> Field[Facility] {
  match self.containing_facility_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_facility(uri))
  }
}
