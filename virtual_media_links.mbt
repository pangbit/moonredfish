///|
/// Reads the supplied VirtualMedia collection using the existing typed reader.
/// Service order, duplicate/inline members, pages and partial results are retained.
/// Empty links/collections yield Null items; inspect failures for per-URI errors.
/// Resolution stays sequential under the existing path and operation budgets.
/// Does not follow Image/action URLs or insert/eject media.
///
/// ```mbt check
/// test {
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     let result = client.list_referenced_virtual_media(uri)
///     ignore(result.items)
///     ignore(result.failures)
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::list_referenced_virtual_media(
  self : Client,
  path : String,
) -> TypedCollection[VirtualMedia] {
  self.read_typed_collection(path, Resource::virtual_media)
}

///|
/// Follows only ComputerSystem/Manager.VirtualMedia with the same typed results.
/// Migrating callers inspect .items and .failures instead of matching Field.
pub async fn Client::virtual_media(
  self : Client,
  owner : Resource,
) -> TypedCollection[VirtualMedia] {
  let path = match owner.json {
    { "VirtualMedia": value, .. } => collection_link(value)
    _ => ""
  }
  self.list_referenced_virtual_media(path)
}

///|
/// Reads only VirtualMedia.ClientCertificates, separately from server Certificates.
/// Same nil, order, duplicate/inline and partial-result contract as certificates().
///
/// ```mbt check
/// test {
///   let read = async fn(
///     client : @moonredfish.Client,
///     owner : @moonredfish.Resource,
///   ) {
///     ignore(client.virtual_media(owner).items)
///     let certificates = client.virtual_media_client_certificates(owner)
///     ignore(certificates.items)
///     ignore(certificates.failures)
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::virtual_media_client_certificates(
  self : Client,
  media : Resource,
) -> TypedCollection[Certificate] {
  let path = match media.json {
    { "ClientCertificates": value, .. } => collection_link(value)
    _ => ""
  }
  self.list_referenced_certificates(path)
}
