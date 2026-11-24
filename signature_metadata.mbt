///|
/// Reads one Signature with existing byte, operation, path and transport limits.
pub async fn Client::get_signature(self : Client, path : String) -> Signature {
  self.read_service_resource(path).signature()
}

///|
/// Reads Signature collections through the shared partial-result reader.
pub async fn Client::list_referenced_signatures(
  self : Client,
  path : String,
) -> TypedCollection[Signature] {
  self.read_typed_collection(path, Resource::signature)
}
