///|
/// Reported spare-set availability, type and provisioning/replenishment durations.
pub struct SpareResourceSet {
  resource : Resource
  online : Field[Bool]
  resource_type : Field[String]
  time_to_provision : Field[String]
  time_to_replenish : Field[String]
}

///|
/// Decodes selected observations without opening location or individual spares.
pub fn Resource::spare_resource_set(
  self : Resource,
) -> SpareResourceSet raise RedfishError {
  let json = self.json
  {
    resource: self,
    online: read_field(json, "OnLine", bool_value),
    resource_type: read_field(json, "ResourceType", string_value),
    time_to_provision: read_field(json, "TimeToProvision", string_value),
    time_to_replenish: read_field(json, "TimeToReplenish", string_value),
  }
}

///|
/// Reads a known spare-set URI without opening its members or alternatives.
pub async fn Client::get_spare_resource_set(
  self : Client,
  uri : String,
) -> SpareResourceSet {
  self.get(uri).spare_resource_set()
}

///|
/// Returns the spare sets directly declared by this storage pool.
pub fn StoragePool::spare_resource_set_uris(
  self : StoragePool,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "SpareResourceSets", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only the pool's declared spare-set summaries; does not gather individual spares.
pub async fn StoragePool::spare_resource_sets(
  self : StoragePool,
  client : Client,
) -> TypedCollection[SpareResourceSet] {
  client.get_objects(
    self.spare_resource_set_uris().value().unwrap_or([]),
    Resource::spare_resource_set,
  )
}
