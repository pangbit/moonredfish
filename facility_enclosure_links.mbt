///|
/// Returns the facility's explicitly declared immediate parent, if any.
pub fn Facility::parent_facility_uri(
  self : Facility,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ContainedByFacility", link_uri)
}

///|
/// Reads only the directly declared parent facility.
pub async fn Facility::parent_facility(
  self : Facility,
  client : Client,
) -> Field[Facility] {
  match self.parent_facility_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_facility(uri))
  }
}

///|
/// Returns the directly contained facility declarations without opening them.
pub fn Facility::child_facility_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "ContainsFacilities", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only explicitly declared direct facilities; never recurses.
pub async fn Facility::child_facilities(
  self : Facility,
  client : Client,
) -> TypedCollection[Facility] {
  client.get_objects(
    self.child_facility_uris().value().unwrap_or([]),
    Resource::facility,
  )
}
