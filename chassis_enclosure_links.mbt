///|
/// Returns the chassis's explicit containing chassis URI, not a URI prefix.
pub fn ChassisInfo::parent_chassis_uri(
  self : ChassisInfo,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ContainedBy", link_uri)
}

///|
/// Reads the directly declared containing chassis, without traversing its parent.
pub async fn ChassisInfo::parent_chassis(
  self : ChassisInfo,
  client : Client,
) -> Field[ChassisInfo] {
  match self.parent_chassis_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get(uri).chassis_info())
  }
}

///|
/// Returns the explicitly declared direct child chassis URIs without fetching.
pub fn ChassisInfo::child_chassis_uris(
  self : ChassisInfo,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "Contains", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only direct child chassis, retaining declaration order and per-URI failures.
pub async fn ChassisInfo::child_chassis(
  self : ChassisInfo,
  client : Client,
) -> TypedCollection[ChassisInfo] {
  client.get_objects(
    self.child_chassis_uris().value().unwrap_or([]),
    Resource::chassis_info,
  )
}
