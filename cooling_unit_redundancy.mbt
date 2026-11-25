///|
fn CoolingUnit::redundancy(
  self : CoolingUnit,
  property : String,
) -> Field[Array[RedundantGroup]] raise RedfishError {
  read_array(self.resource.json, property, parse_redundant_group)
}

///|
/// Returns the unit's declared cooling-unit groups without resolving members.
pub fn CoolingUnit::cooling_unit_redundancy(
  self : CoolingUnit,
) -> Field[Array[RedundantGroup]] raise RedfishError {
  self.redundancy("CoolingUnitRedundancy")
}

///|
/// Returns the unit's declared connector groups, not its connector inventory.
pub fn CoolingUnit::coolant_connector_redundancy(
  self : CoolingUnit,
) -> Field[Array[RedundantGroup]] raise RedfishError {
  self.redundancy("CoolantConnectorRedundancy")
}

///|
/// Returns the unit's declared filter groups without resolving members.
pub fn CoolingUnit::filter_redundancy(
  self : CoolingUnit,
) -> Field[Array[RedundantGroup]] raise RedfishError {
  self.redundancy("FilterRedundancy")
}

///|
/// Returns the unit's declared pump groups without resolving members.
pub fn CoolingUnit::pump_redundancy(
  self : CoolingUnit,
) -> Field[Array[RedundantGroup]] raise RedfishError {
  self.redundancy("PumpRedundancy")
}
