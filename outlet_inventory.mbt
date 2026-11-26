///|
/// Reported outlet receptacle, voltage class, rating, and health.
pub struct Outlet {
  resource : Resource
  outlet_type : Field[String]
  voltage_type : Field[String]
  nominal_voltage : Field[String]
  phase_wiring_type : Field[String]
  rated_current_amps : Field[Double]
  status : Field[Health]
}

///|
/// Decodes physical outlet metadata without following sources or power controls.
pub fn Resource::outlet(self : Resource) -> Outlet raise RedfishError {
  let json = self.json
  {
    resource: self,
    outlet_type: read_field(json, "OutletType", string_value),
    voltage_type: read_field(json, "VoltageType", string_value),
    nominal_voltage: read_field(json, "NominalVoltage", string_value),
    phase_wiring_type: read_field(json, "PhaseWiringType", string_value),
    rated_current_amps: read_field(json, "RatedCurrentAmps", number_value),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// The conductor combination reported by this outlet.
pub fn Outlet::electrical_context(self : Outlet) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ElectricalContext", string_value)
}

///|
/// User-assigned consumer names in their reported order, including null entries.
pub fn Outlet::electrical_consumer_names(
  self : Outlet,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "ElectricalConsumerNames", nullable_string_value)
}

///|
/// The user-assigned label from this outlet's saved record.
pub fn Outlet::user_label(self : Outlet) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "UserLabel", string_value)
}

///|
/// The power state reported by this outlet.
pub fn Outlet::power_state(self : Outlet) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PowerState", string_value)
}

///|
/// Whether this outlet reports a delayed change of power state.
pub fn Outlet::power_state_in_transition(
  self : Outlet,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "PowerStateInTransition", bool_value)
}

///|
/// Reads an outlet at its already-known URI.
pub async fn Client::get_outlet(self : Client, path : String) -> Outlet {
  self.get(path).outlet()
}

///|
/// Lists only the outlet resources advertised by this distribution unit.
pub async fn PowerDistribution::outlets(
  self : PowerDistribution,
  client : Client,
) -> TypedCollection[Outlet] {
  let uri = read_field(self.resource.json, "Outlets", link_uri).value().unwrap_or("")
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(uri, Resource::outlet)
}
