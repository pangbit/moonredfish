///|
/// Declared cooling functionality physically contained in this chassis.
/// This is not the separate Links.CooledBy relationship.
pub fn ChassisInfo::cooling_unit_links(
  self : ChassisInfo,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "CoolingUnits", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads the cooling units this chassis explicitly declares, with per-URI errors.
pub async fn ChassisInfo::cooling_units(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[CoolingUnit] {
  client.get_objects(
    self.cooling_unit_links().value().unwrap_or([]),
    Resource::cooling_unit,
  )
}

///|
/// Returns the chassis URIs this cooling unit declares as physical containers.
pub fn CoolingUnit::chassis_links(
  self : CoolingUnit,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "Chassis", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only the chassis this cooling unit explicitly declares.
pub async fn CoolingUnit::chassis(
  self : CoolingUnit,
  client : Client,
) -> TypedCollection[ChassisInfo] {
  client.get_objects(self.chassis_links().value().unwrap_or([]), Resource::chassis_info)
}
