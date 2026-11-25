///|
/// Returns only ServiceRoot's declared provider, not a Managers collection member.
pub fn Resource::manager_providing_service_uri(
  self : Resource,
) -> Field[String] raise RedfishError {
  nested_field(self.json, "Links", "ManagerProvidingService", link_uri)
}

///|
/// Reads the service provider's manager summary without opening its subresources.
pub async fn Client::manager_providing_service(
  self : Client,
  root : Resource,
) -> Field[ManagerInfo] {
  match root.manager_providing_service_uri() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(self.get(uri).manager_info())
  }
}
