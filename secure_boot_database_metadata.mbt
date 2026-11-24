///|
/// Reads one SecureBootDatabase with existing byte, operation, path and transport limits.
pub async fn Client::get_secure_boot_database(
  self : Client,
  path : String,
) -> SecureBootDatabase {
  self.read_service_resource(path).secure_boot_database()
}

///|
/// Reads SecureBootDatabase collections through the shared partial-result reader.
pub async fn Client::list_referenced_secure_boot_databases(
  self : Client,
  path : String,
) -> TypedCollection[SecureBootDatabase] {
  self.read_typed_collection(path, Resource::secure_boot_database)
}

///|
/// Reads the database certificate collection without adding or resetting keys.
pub async fn SecureBootDatabase::certificates(
  self : SecureBootDatabase,
  client : Client,
) -> TypedCollection[Certificate] {
  client.list_referenced_certificates(self.certificates_path)
}

///|
/// Reads the database signature collection without adding or resetting keys.
pub async fn SecureBootDatabase::signatures(
  self : SecureBootDatabase,
  client : Client,
) -> TypedCollection[Signature] {
  client.get_collection_objects(self.signatures_path, Resource::signature)
}
