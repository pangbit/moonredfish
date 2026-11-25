///|
/// Selected identity and reported status of a DCIM power domain.
pub struct PowerDomain {
  resource : Resource
  status : Field[Health]
}

///|
/// Decodes a power domain summary without opening individual distribution units.
pub fn Resource::power_domain(self : Resource) -> PowerDomain raise RedfishError {
  { resource: self, status: read_field(self.json, "Status", parse_health) }
}

///|
/// Reads a known power domain URI without following its equipment.
pub async fn Client::get_power_domain(self : Client, uri : String) -> PowerDomain {
  self.get(uri).power_domain()
}

///|
/// Lists a known power domain collection without requesting expansion.
pub async fn Client::list_referenced_power_domains(
  self : Client,
  uri : String,
) -> TypedCollection[PowerDomain] {
  let navigation = { ..self, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::power_domain)
}

///|
/// Returns the power domain collection declared by this facility.
pub fn Facility::power_domains_uri(
  self : Facility,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PowerDomains", link_uri)
}

///|
/// Reads only this facility's declared power domains, not their equipment.
pub async fn Facility::power_domains(
  self : Facility,
  client : Client,
) -> TypedCollection[PowerDomain] {
  client.list_referenced_power_domains(
    self.power_domains_uri().value().unwrap_or(""),
  )
}
