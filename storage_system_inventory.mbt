///|
/// Returns the system's reported hosting roles unmodified and in order.
pub fn SystemInfo::hosting_roles(
  self : SystemInfo,
) -> Field[Array[String]] raise RedfishError {
  read_array(self.resource.json, "HostingRoles", string_value)
}

///|
/// Reads the separate StorageSystems collection explicitly advertised by the root.
pub async fn Client::list_storage_systems(
  self : Client,
  root : Resource,
) -> TypedCollection[SystemInfo] {
  let uri = read_field(root.json, "StorageSystems", link_uri).value().unwrap_or("")
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::system_info)
}
