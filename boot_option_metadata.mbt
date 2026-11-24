///|
/// Reads one BootOption with existing byte, operation, path and transport limits.
pub async fn Client::get_boot_option(
  self : Client,
  path : String,
) -> BootOption {
  self.read_service_resource(path).boot_option()
}

///|
/// Reads BootOption collections through the shared partial-result reader.
pub async fn Client::list_referenced_boot_options(
  self : Client,
  path : String,
) -> TypedCollection[BootOption] {
  self.read_typed_collection(path, Resource::boot_option)
}

///|
/// Reads top-level RelatedItem links in order as generic Entity resources.
pub async fn BootOption::related_item(
  self : BootOption,
  client : Client,
) -> TypedCollection[Resource] {
  let paths = match
    read_field(self.resource.json, "RelatedItem", typed_collection_array) {
    Missing | Null => []
    Value(values) => values.map(collection_link)
  }
  client.get_objects(paths, resource => resource)
}
