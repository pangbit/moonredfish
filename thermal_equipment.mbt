///|
/// Service-level thermal equipment status and declared cooling-loop redundancy.
pub struct ThermalEquipment {
  resource : Resource
  status : Field[Health]
  cooling_loop_redundancy : Field[Array[RedundantGroup]]
}

///|
/// Decodes the service's reported thermal equipment summary locally.
pub fn Resource::thermal_equipment(
  self : Resource,
) -> ThermalEquipment raise RedfishError {
  {
    resource: self,
    status: read_field(self.json, "Status", parse_health),
    cooling_loop_redundancy: read_array(
      self.json,
      "CoolingLoopRedundancy",
      parse_redundant_group,
    ),
  }
}

///|
/// Reads a ThermalEquipment summary at its known URI.
pub async fn Client::get_thermal_equipment(
  self : Client,
  path : String,
) -> ThermalEquipment {
  self.get(path).thermal_equipment()
}

///|
/// Reads only the ThermalEquipment summary explicitly advertised by the service root.
pub async fn Client::thermal_equipment(
  self : Client,
  root : Resource,
) -> Field[ThermalEquipment] {
  self.linked_inventory_singleton(
    root,
    "ThermalEquipment",
    Resource::thermal_equipment,
  )
}
