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

///|
/// Returns the saved controller's explicitly declared battery paths in order.
/// An unreadable link keeps its slot as None. No target body is read.
pub fn StorageController::battery_links(
  self : StorageController,
) -> Field[Array[String?]] raise RedfishError {
  nested_field(self.resource.json, "Links", "Batteries", value => {
    typed_collection_array(value).map(item => {
      let path = link_uri(item) catch {
        _ => return None
      }
      Some(path)
    })
  })
}
