///|
async fn Facility::read_power_distribution(
  self : Facility,
  client : Client,
  role : String,
) -> TypedCollection[PowerDistribution] {
  client.get_objects(
    self.declared_peer_uris(role).value().unwrap_or([]),
    Resource::power_distribution,
  )
}

///|
/// Returns this facility's directly declared rack-level PDUs, not a domain's list.
pub fn Facility::rack_pdu_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("RackPDUs")
}

///|
/// Reads only this facility's declared rack-level PDUs summaries.
pub async fn Facility::rack_pdus(
  self : Facility,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_power_distribution(client, "RackPDUs")
}

///|
/// Returns this facility's directly declared floor-level PDUs, not a domain's list.
pub fn Facility::floor_pdu_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("FloorPDUs")
}

///|
/// Reads only this facility's declared floor-level PDUs summaries.
pub async fn Facility::floor_pdus(
  self : Facility,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_power_distribution(client, "FloorPDUs")
}

///|
/// Returns this facility's directly declared electrical buses, not a domain's list.
pub fn Facility::electrical_bus_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("ElectricalBuses")
}

///|
/// Reads only this facility's declared electrical buses summaries.
pub async fn Facility::electrical_buses(
  self : Facility,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_power_distribution(client, "ElectricalBuses")
}

///|
/// Returns this facility's directly declared power shelves, not a domain's list.
pub fn Facility::power_shelf_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("PowerShelves")
}

///|
/// Reads only this facility's declared power shelves summaries.
pub async fn Facility::power_shelves(
  self : Facility,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_power_distribution(client, "PowerShelves")
}

///|
/// Returns this facility's directly declared switchgear, not a domain's list.
pub fn Facility::switchgear_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("Switchgear")
}

///|
/// Reads only this facility's declared switchgear summaries.
pub async fn Facility::switchgear(
  self : Facility,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_power_distribution(client, "Switchgear")
}

///|
/// Returns this facility's directly declared transfer switches, not a domain's list.
pub fn Facility::transfer_switch_uris(
  self : Facility,
) -> Field[Array[String]] raise RedfishError {
  self.declared_peer_uris("TransferSwitches")
}

///|
/// Reads only this facility's declared transfer switches summaries.
pub async fn Facility::transfer_switches(
  self : Facility,
  client : Client,
) -> TypedCollection[PowerDistribution] {
  self.read_power_distribution(client, "TransferSwitches")
}
