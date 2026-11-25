///|
/// Reads only the declared chassis URIs at the other end of this connector.
pub fn CoolantConnector::connected_chassis_links(
  self : CoolantConnector,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "ConnectedChassis", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads the declared loop URI without treating the loop name as a link.
pub fn CoolantConnector::connected_cooling_loop_link(
  self : CoolantConnector,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ConnectedCoolingLoop", link_uri)
}

///|
/// Reads the declared cooling unit URI, which is separate from the loop URI.
pub fn CoolantConnector::connected_cooling_unit_link(
  self : CoolantConnector,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ConnectedCoolingUnit", link_uri)
}

///|
/// Explicitly reads the declared connected chassis, retaining per-URI errors.
pub async fn CoolantConnector::connected_chassis(
  self : CoolantConnector,
  client : Client,
) -> TypedCollection[ChassisInfo] {
  client.get_objects(
    self.connected_chassis_links().value().unwrap_or([]),
    Resource::chassis_info,
  )
}

///|
/// Explicitly reads the declared connected loop without following its peers.
pub async fn CoolantConnector::connected_cooling_loop(
  self : CoolantConnector,
  client : Client,
) -> Field[CoolingLoop] {
  match self.connected_cooling_loop_link() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_cooling_loop(uri))
  }
}

///|
/// Explicitly reads the declared connected cooling unit without further reads.
pub async fn CoolantConnector::connected_cooling_unit(
  self : CoolantConnector,
  client : Client,
) -> Field[CoolingUnit] {
  match self.connected_cooling_unit_link() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_cooling_unit(uri))
  }
}
