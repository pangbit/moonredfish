///|
/// Reported receive/transmit byte and error totals for a selected port.
pub struct PortMetrics {
  resource : Resource
  rx_bytes : Field[Int64]
  tx_bytes : Field[Int64]
  rx_errors : Field[Int64]
  tx_errors : Field[Int64]
}

///|
/// Decodes only protocol-independent port byte and error counts.
pub fn Resource::port_metrics(self : Resource) -> PortMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    rx_bytes: read_field(json, "RXBytes", model_integer),
    tx_bytes: read_field(json, "TXBytes", model_integer),
    rx_errors: read_field(json, "RXErrors", model_integer),
    tx_errors: read_field(json, "TXErrors", model_integer),
  }
}

///|
/// Reads a known PortMetrics URI.
pub async fn Client::get_port_metrics(
  self : Client,
  path : String,
) -> PortMetrics {
  self.get(path).port_metrics()
}

///|
/// Resolves only the metrics reported by this port.
pub async fn Port::metrics(self : Port, client : Client) -> Field[PortMetrics] {
  client.linked_inventory_singleton(self.resource, "Metrics", Resource::port_metrics)
}
