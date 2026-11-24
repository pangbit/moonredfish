///|
/// Fetches the supplied account URI and decodes the existing account read model.
/// Does not traverse Keys, certificates or roles and does not change authentication.
pub async fn Client::get_manager_account(
  self : Client,
  path : String,
) -> ManagerAccount {
  self.get(path).manager_account()
}

///|
/// Fetches the supplied role URI without deriving effective permissions.
pub async fn Client::get_role(self : Client, path : String) -> Role {
  self.get(path).role()
}

///|
/// Fetches reported certificate metadata using the existing bounded GET.
/// The certificate string is returned unchanged; it is never installed or used.
///
/// ```mbt check
/// test {
///   let read = async fn(client : @moonredfish.Client, path : String) {
///     ignore(client.get_manager_account(path))
///     ignore(client.get_role(path))
///     ignore(client.get_certificate(path))
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::get_certificate(
  self : Client,
  path : String,
) -> Certificate {
  self.get(path).certificate()
}
