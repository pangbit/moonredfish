///|
fn Storage::placement_uris(
  self : Storage,
  key : String,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", key, value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Returns attached storage enclosure chassis URIs without opening them.
pub fn Storage::enclosure_uris(
  self : Storage,
) -> Field[Array[String]] raise RedfishError {
  self.placement_uris("Enclosures")
}

///|
/// Reads directly declared attached storage enclosures without following inventories.
pub async fn Storage::enclosures(
  self : Storage,
  client : Client,
) -> TypedCollection[ChassisInfo] {
  client.get_objects(
    self.enclosure_uris().value().unwrap_or([]),
    Resource::chassis_info,
  )
}

///|
/// Returns the separate storage systems explicitly hosting this subsystem.
pub fn Storage::hosting_storage_system_uris(
  self : Storage,
) -> Field[Array[String]] raise RedfishError {
  self.placement_uris("HostingStorageSystems")
}

///|
/// Reads only the declared storage host summaries without opening their storage.
pub async fn Storage::hosting_storage_systems(
  self : Storage,
  client : Client,
) -> TypedCollection[SystemInfo] {
  client.get_objects(
    self.hosting_storage_system_uris().value().unwrap_or([]),
    Resource::system_info,
  )
}
