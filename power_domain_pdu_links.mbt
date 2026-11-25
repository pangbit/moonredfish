///|
fn PowerDomain::distribution_uris(
  self : PowerDomain,
  role : String,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", role, value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Returns this domain's rack PDU declarations, not the service-wide collection.
pub fn PowerDomain::rack_pdu_uris(
  self : PowerDomain,
) -> Field[Array[String]] raise RedfishError {
  self.distribution_uris("RackPDUs")
}

///|
/// Reads only directly linked rack-level distribution unit summaries.
pub async fn PowerDomain::rack_pdus(
  self : PowerDomain,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  client.get_objects(
    self.rack_pdu_uris().value().unwrap_or([]),
    Resource::power_distribution,
  )
}

///|
/// Returns this domain's separately declared floor PDU links.
pub fn PowerDomain::floor_pdu_uris(
  self : PowerDomain,
) -> Field[Array[String]] raise RedfishError {
  self.distribution_uris("FloorPDUs")
}

///|
/// Reads only directly linked floor-level distribution unit summaries.
pub async fn PowerDomain::floor_pdus(
  self : PowerDomain,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  client.get_objects(
    self.floor_pdu_uris().value().unwrap_or([]),
    Resource::power_distribution,
  )
}
