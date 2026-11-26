///|
/// Reported coolant properties and service history for one resource.
pub struct Coolant {
  coolant_type : Field[String]
  additive_name : Field[String]
  additive_percent : Field[Double]
  service_hours : Field[Double]
  rated_service_hours : Field[Double]
  density_kg_per_cubic_meter : Field[Double]
  specific_heat_kj_per_kg_k : Field[Double]
  serviced_date : Field[String]
}

///|
fn parse_coolant(body : Json) -> Coolant raise RedfishError {
  {
    coolant_type: read_field(body, "CoolantType", string_value),
    additive_name: read_field(body, "AdditiveName", string_value),
    additive_percent: read_field(body, "AdditivePercent", number_value),
    service_hours: read_field(body, "ServiceHours", number_value),
    rated_service_hours: read_field(body, "RatedServiceHours", number_value),
    density_kg_per_cubic_meter: read_field(
      body, "DensityKgPerCubicMeter", number_value,
    ),
    specific_heat_kj_per_kg_k: read_field(
      body, "SpecificHeatkJoulesPerKgK", number_value,
    ),
    serviced_date: read_field(body, "ServicedDate", string_value),
  }
}

///|
/// Reads the coolant object embedded in this connector.
pub fn CoolantConnector::coolant(
  self : CoolantConnector,
) -> Field[Coolant] raise RedfishError {
  read_field(self.resource.json, "Coolant", parse_coolant)
}

///|
/// Reads the coolant object embedded in this loop.
pub fn CoolingLoop::coolant(
  self : CoolingLoop,
) -> Field[Coolant] raise RedfishError {
  read_field(self.resource.json, "Coolant", parse_coolant)
}

///|
/// Reads the coolant object embedded in this unit.
pub fn CoolingUnit::coolant(
  self : CoolingUnit,
) -> Field[Coolant] raise RedfishError {
  read_field(self.resource.json, "Coolant", parse_coolant)
}
