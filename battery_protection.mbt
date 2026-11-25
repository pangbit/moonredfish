///|
fn Battery::protected_links(
  self : Battery,
  key : String,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", key, value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Returns the memory URIs this battery declares it protects, without reading them.
pub fn Battery::protected_memory_links(
  self : Battery,
) -> Field[Array[String]] raise RedfishError {
  self.protected_links("Memory")
}

///|
/// Returns the storage controller URIs this battery declares it protects.
pub fn Battery::protected_storage_controller_links(
  self : Battery,
) -> Field[Array[String]] raise RedfishError {
  self.protected_links("StorageControllers")
}

///|
/// Reads only the declared protected memory resources, retaining per-URI failures.
pub async fn Battery::protected_memory(
  self : Battery,
  client : Client,
) -> TypedCollection[Memory] {
  client.get_objects(
    self.protected_memory_links().value().unwrap_or([]),
    Resource::memory,
  )
}

///|
/// Reads only the declared protected controllers, retaining per-URI failures.
pub async fn Battery::protected_storage_controllers(
  self : Battery,
  client : Client,
) -> TypedCollection[StorageController] {
  client.get_objects(
    self.protected_storage_controller_links().value().unwrap_or([]),
    Resource::storage_controller,
  )
}
