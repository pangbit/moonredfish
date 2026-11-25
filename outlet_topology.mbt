///|
/// Returns only the outlet URIs declared in this circuit's Links.Outlets.
pub fn Circuit::outlet_links(
  self : Circuit,
) -> Field[Array[String]] raise RedfishError {
  nested_field(self.resource.json, "Links", "Outlets", value => {
    typed_collection_array(value).map(link_uri)
  })
}

///|
/// Explicitly reads the circuit's declared outlets and retains failures by URI.
pub async fn Circuit::outlets(
  self : Circuit,
  client : Client,
) -> TypedCollection[Outlet] {
  client.get_objects(self.outlet_links().value().unwrap_or([]), Resource::outlet)
}

///|
/// Returns the outlet's explicit branch circuit, not a distribution circuit.
pub fn Outlet::branch_circuit_link(
  self : Outlet,
) -> Field[String] raise RedfishError {
  nested_field(self.resource.json, "Links", "BranchCircuit", link_uri)
}

///|
/// Explicitly reads the outlet's declared branch, without following other links.
pub async fn Outlet::branch_circuit(
  self : Outlet,
  client : Client,
) -> Field[Circuit] {
  match self.branch_circuit_link() {
    Missing => Missing
    Null => Null
    Value(uri) => Value(client.get_circuit(uri))
  }
}
