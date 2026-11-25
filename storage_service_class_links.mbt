///|
/// Returns this storage service's own advertised class catalog.
pub fn StorageService::classes_of_service_uri(
  self : StorageService,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ClassesOfService", link_uri)
}

///|
/// Reads the advertised class summaries without reading policy lines.
pub async fn StorageService::classes_of_service(
  self : StorageService,
  client : Client,
) -> TypedCollection[ClassOfService] {
  client.list_referenced_classes_of_service(
    self.classes_of_service_uri().value().unwrap_or(""),
  )
}

///|
/// Reads the modern declared default class, without choosing one from the catalog.
pub async fn StorageService::default_class_of_service(
  self : StorageService,
  client : Client,
) -> Field[ClassOfService] {
  client.linked_inventory_singleton(
    self.resource,
    "DefaultClassOfService",
    Resource::class_of_service,
  )
}
