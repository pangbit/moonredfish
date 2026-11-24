///|
/// Reads the server certificate collection without contacting the image URI.
pub async fn VirtualMedia::certificates(
  self : VirtualMedia,
  client : Client,
) -> TypedCollection[Certificate] {
  client.certificates(self.resource)
}

///|
/// Reads client identity certificates separately from server certificates.
pub async fn VirtualMedia::client_certificates(
  self : VirtualMedia,
  client : Client,
) -> TypedCollection[Certificate] {
  client.virtual_media_client_certificates(self.resource)
}
