///|
async fn PowerDomain::read_distribution(
  self : PowerDomain,
  client : Client,
  role : String,
) -> TypedCollection[PowerDistribution] {
  client.get_objects(
    self.distribution_uris(role).value().unwrap_or([]),
    Resource::power_distribution,
  )
}

///|
/// Returns only this domain's declared electrical bus URIs.
pub fn PowerDomain::electrical_bus_uris(
  self : PowerDomain,
) -> Field[Array[String]] raise RedfishError {
  self.distribution_uris("ElectricalBuses")
}

///|
/// Reads only the domain's declared electrical bus summaries.
pub async fn PowerDomain::electrical_buses(
  self : PowerDomain,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_distribution(client, "ElectricalBuses")
}

///|
/// Returns only this domain's declared power shelf URIs.
pub fn PowerDomain::power_shelf_uris(
  self : PowerDomain,
) -> Field[Array[String]] raise RedfishError {
  self.distribution_uris("PowerShelves")
}

///|
/// Reads only the domain's declared power shelf summaries.
pub async fn PowerDomain::power_shelves(
  self : PowerDomain,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_distribution(client, "PowerShelves")
}

///|
/// Returns only this domain's declared switchgear URIs.
pub fn PowerDomain::switchgear_uris(
  self : PowerDomain,
) -> Field[Array[String]] raise RedfishError {
  self.distribution_uris("Switchgear")
}

///|
/// Reads only the domain's declared switchgear summaries.
pub async fn PowerDomain::switchgear(
  self : PowerDomain,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_distribution(client, "Switchgear")
}

///|
/// Returns only this domain's declared transfer switch URIs.
pub fn PowerDomain::transfer_switch_uris(
  self : PowerDomain,
) -> Field[Array[String]] raise RedfishError {
  self.distribution_uris("TransferSwitches")
}

///|
/// Reads only the domain's declared transfer switch summaries.
pub async fn PowerDomain::transfer_switches(
  self : PowerDomain,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_distribution(client, "TransferSwitches")
}
