///|
/// Circuit identity, reported health and nominal/rated electrical values.
pub struct Circuit {
  resource : Resource
  circuit_type : Field[String]
  nominal_voltage : Field[String]
  nominal_frequency_hz : Field[Double]
  rated_current_amps : Field[Double]
  status : Field[Health]
}

///|
/// Decodes selected circuit metadata without following sensors or controls.
pub fn Resource::circuit(self : Resource) -> Circuit raise RedfishError {
  let json = self.json
  {
    resource: self,
    circuit_type: read_field(json, "CircuitType", string_value),
    nominal_voltage: read_field(json, "NominalVoltage", string_value),
    nominal_frequency_hz: read_field(json, "NominalFrequencyHz", number_value),
    rated_current_amps: read_field(json, "RatedCurrentAmps", number_value),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reported condition of the circuit's overcurrent protection device.
pub fn Circuit::breaker_state(self : Circuit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "BreakerState", string_value)
}

///|
/// Power state reported by this circuit.
pub fn Circuit::power_state(self : Circuit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PowerState", string_value)
}

///|
/// Whether the circuit reports a pending delayed change of power state.
pub fn Circuit::power_state_in_transition(self : Circuit) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "PowerStateInTransition", bool_value)
}

///|
/// User-assigned label reported by this circuit.
pub fn Circuit::user_label(self : Circuit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "UserLabel", string_value)
}

///|
/// Whether the circuit is designated critical in its saved record.
pub fn Circuit::critical_circuit(self : Circuit) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "CriticalCircuit", bool_value)
}

///|
/// Reported name of the upstream electrical source.
pub fn Circuit::electrical_source_name(self : Circuit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ElectricalSourceName", string_value)
}

///|
/// Reported phase and conductor configuration.
pub fn Circuit::phase_wiring_type(self : Circuit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PhaseWiringType", string_value)
}

///|
/// Reported voltage type, such as AC or DC.
pub fn Circuit::voltage_type(self : Circuit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "VoltageType", string_value)
}

///|
/// Physical plug designation reported by this circuit.
pub fn Circuit::plug_type(self : Circuit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "PlugType", string_value)
}

///|
/// The conductor combination reported by this circuit.
pub fn Circuit::electrical_context(self : Circuit) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "ElectricalContext", string_value)
}

///|
/// User-assigned consumer names in their reported order, including null entries.
pub fn Circuit::electrical_consumer_names(
  self : Circuit,
) -> Field[Array[Field[String]]] raise RedfishError {
  read_array(self.resource.json, "ElectricalConsumerNames", nullable_string_value)
}

///|
/// Reads a circuit at its already-known URI.
pub async fn Client::get_circuit(self : Client, path : String) -> Circuit {
  self.get(path).circuit()
}

///|
async fn PowerDistribution::collect_circuits(
  self : PowerDistribution,
  client : Client,
  property : String,
) -> TypedCollection[Circuit] {
  let path = read_field(self.resource.json, property, link_uri).value().unwrap_or("")
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(path, Resource::circuit)
}

///|
/// Lists only the input circuits explicitly advertised by this distribution unit.
pub async fn PowerDistribution::mains(
  self : PowerDistribution,
  client : Client,
) -> TypedCollection[Circuit] {
  self.collect_circuits(client, "Mains")
}

///|
/// Lists only the branch circuits explicitly advertised by this distribution unit.
pub async fn PowerDistribution::branches(
  self : PowerDistribution,
  client : Client,
) -> TypedCollection[Circuit] {
  self.collect_circuits(client, "Branches")
}

///|
/// Lists only the feeder circuits explicitly advertised by this distribution unit.
pub async fn PowerDistribution::feeders(
  self : PowerDistribution,
  client : Client,
) -> TypedCollection[Circuit] {
  self.collect_circuits(client, "Feeders")
}

///|
/// Lists only the subfeed circuits explicitly advertised by this distribution unit.
pub async fn PowerDistribution::subfeeds(
  self : PowerDistribution,
  client : Client,
) -> TypedCollection[Circuit] {
  self.collect_circuits(client, "Subfeeds")
}
