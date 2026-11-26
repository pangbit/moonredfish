///|
/// A volume consistency group's identity and reported consistency type.
pub struct ConsistencyGroup {
  resource : Resource
  consistency_type : Field[String]
}

///|
/// Decodes the group summary without reading its member volumes or replicas.
pub fn Resource::consistency_group(
  self : Resource,
) -> ConsistencyGroup raise RedfishError {
  {
    resource: self,
    consistency_type: read_field(self.json, "ConsistencyType", string_value),
  }
}

///|
/// Returns the volume's declared consistency group URIs in order.
pub fn Volume::consistency_group_uris(
  self : Volume,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "ConsistencyGroups", value => {
    typed_collection_array(value).map(collection_link)
  })
}

///|
/// Reads the declared groups in one hop, retaining member failures by URI.
pub async fn Volume::consistency_groups(
  self : Volume,
  client : Client,
) -> TypedCollection[ConsistencyGroup] {
  client.get_objects(
    self.consistency_group_uris().value().unwrap_or([]),
    Resource::consistency_group,
  )
}
