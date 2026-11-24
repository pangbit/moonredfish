///|
/// Reads one SecureBoot resource with existing byte, operation, path and transport limits.
pub async fn Client::get_secure_boot(
  self : Client,
  path : String,
) -> SecureBoot {
  self.read_service_resource(path).secure_boot()
}

///|
/// Reads SecureBoot collections through the shared partial-result reader.
pub async fn Client::list_referenced_secure_boots(
  self : Client,
  path : String,
) -> TypedCollection[SecureBoot] {
  self.read_typed_collection(path, Resource::secure_boot)
}

///|
/// Reads SecureBootDatabases without changing keys or boot configuration.
pub async fn SecureBoot::secure_boot_databases(
  self : SecureBoot,
  client : Client,
) -> TypedCollection[SecureBootDatabase] {
  client.get_collection_objects(
    self.databases_path,
    Resource::secure_boot_database,
  )
}
