///|
/// Returns the facility declared by this chassis, without resolving its parent.
pub fn ChassisInfo::facility_uri(
  self : ChassisInfo,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "Facility", link_uri)
}

///|
/// Reads this chassis's declared facility only, without following relationships.
pub async fn ChassisInfo::facility(
  self : ChassisInfo,
  client : Client,
) -> Field[Facility] {
  match self.facility_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_facility(uri))
  }
}

///|
/// Returns the chassis this facility explicitly declares as directly contained.
pub fn Facility::contained_chassis_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "ContainsChassis", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads the declared chassis array only, not child facilities or enclosures.
pub async fn Facility::contained_chassis(
  self : Facility,
  client : Client,
) -> TypedCollection[ChassisInfo] {
  client.get_objects(
    self.contained_chassis_uris().value().unwrap_or([]),
    Resource::chassis_info,
  )
}
