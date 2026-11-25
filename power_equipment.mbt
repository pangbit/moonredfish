///|
/// Reported service-level power equipment health and collection declarations.
pub struct PowerEquipment {
  resource : Resource
  status : Field[Health]
  electrical_buses_uri : Field[String]
  floor_pdus_uri : Field[String]
  power_shelves_uri : Field[String]
  rack_pdus_uri : Field[String]
  switchgear_uri : Field[String]
  transfer_switches_uri : Field[String]
}

///|
/// Decodes only the equipment summary, without reading distribution units.
pub fn Resource::power_equipment(
  self : Resource,
) -> PowerEquipment raise RedfishError {
  let json = self.json
  {
    resource: self,
    status: read_field(json, "Status", parse_health),
    electrical_buses_uri: read_field(json, "ElectricalBuses", link_uri),
    floor_pdus_uri: read_field(json, "FloorPDUs", link_uri),
    power_shelves_uri: read_field(json, "PowerShelves", link_uri),
    rack_pdus_uri: read_field(json, "RackPDUs", link_uri),
    switchgear_uri: read_field(json, "Switchgear", link_uri),
    transfer_switches_uri: read_field(json, "TransferSwitches", link_uri),
  }
}

///|
/// Reads the equipment summary at its known URI.
pub async fn Client::get_power_equipment(
  self : Client,
  path : String,
) -> PowerEquipment {
  self.get(path).power_equipment()
}

///|
/// Reads only the PowerEquipment explicitly advertised by the service root.
pub async fn Client::power_equipment(
  self : Client,
  root : Resource,
) -> Field[PowerEquipment] {
  self.linked_inventory_singleton(root, "PowerEquipment", Resource::power_equipment)
}
