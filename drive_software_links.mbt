///|
/// Returns the drive's explicitly designated active firmware metadata URI.
pub fn Drive::active_software_image_uri(
  self : Drive,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "ActiveSoftwareImage", link_uri)
}

///|
/// Reads only the declared active SoftwareInventory summary, not an image file.
pub async fn Drive::active_software_image(
  self : Drive,
  client : Client,
) -> Field[SoftwareInventory] {
  match self.active_software_image_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get(uri).software_inventory())
  }
}

///|
/// Returns the separate set of firmware metadata links that apply to this drive.
pub fn Drive::software_image_uris(
  self : Drive,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "SoftwareImages", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Reads only the declared SoftwareInventory entries, without download or update.
pub async fn Drive::software_images(
  self : Drive,
  client : Client,
) -> TypedCollection[SoftwareInventory] {
  client.get_objects(
    self.software_image_uris().value().unwrap_or([]),
    Resource::software_inventory,
  )
}
