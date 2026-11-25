///|
/// Returns the manager's designated active firmware metadata URI.
pub fn ManagerInfo::active_software_image_uri(
  self : ManagerInfo,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ActiveSoftwareImage", link_uri)
}

///|
/// Reads only reported active software metadata, not the manager version string or a file.
pub async fn ManagerInfo::active_software_image(
  self : ManagerInfo,
  client : Client,
) -> Field[SoftwareInventory] {
  match self.active_software_image_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get(uri).software_inventory())
  }
}

///|
/// Returns this manager's separate applicable firmware metadata declarations.
pub fn ManagerInfo::software_image_uris(
  self : ManagerInfo,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "SoftwareImages", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only the manager's declared applicable SoftwareInventory summaries.
pub async fn ManagerInfo::software_images(
  self : ManagerInfo,
  client : Client,
) -> TypedCollection[SoftwareInventory] {
  client.get_objects(
    self.software_image_uris().value().unwrap_or([]),
    Resource::software_inventory,
  )
}
