///|
fn Facility::declared_peer_uris(
  self : Facility,
  role : String,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", role, value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Returns the liquid distribution units explicitly declared by this facility.
pub fn Facility::cdu_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("CDUs")
}

///|
/// Reads only this facility's declared CDU summaries.
pub async fn Facility::cdus(
  self : Facility,
  client : Client,
) -> TypedCollection[CoolingUnit] {
  client.get_objects(self.cdu_uris().value().unwrap_or([]), Resource::cooling_unit)
}

///|
/// Returns directly declared facility cooling loops without opening them.
pub fn Facility::cooling_loop_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("CoolingLoops")
}

///|
/// Reads only this facility's declared cooling loop summaries.
pub async fn Facility::cooling_loops(
  self : Facility,
  client : Client,
) -> TypedCollection[CoolingLoop] {
  client.get_objects(
    self.cooling_loop_uris().value().unwrap_or([]),
    Resource::cooling_loop,
  )
}

///|
/// Returns the facility's explicit immersion unit URIs, separate from its CDUs.
pub fn Facility::immersion_unit_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("ImmersionUnits")
}

///|
/// Reads only this facility's declared immersion unit summaries.
pub async fn Facility::immersion_units(
  self : Facility,
  client : Client,
) -> TypedCollection[CoolingUnit] {
  client.get_objects(
    self.immersion_unit_uris().value().unwrap_or([]),
    Resource::cooling_unit,
  )
}
