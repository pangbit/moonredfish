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

///|
/// Selected frame, discard and receive frame-check counters for a port.
pub struct PortNetworkingMetrics {
  rx_frames : Field[Int64]
  tx_frames : Field[Int64]
  rx_broadcast_frames : Field[Int64]
  tx_broadcast_frames : Field[Int64]
  rx_unicast_frames : Field[Int64]
  tx_unicast_frames : Field[Int64]
  rx_multicast_frames : Field[Int64]
  tx_multicast_frames : Field[Int64]
  rx_discards : Field[Int64]
  tx_discards : Field[Int64]
  rx_fcs_errors : Field[Int64]
}

///|
fn parse_port_networking_metrics(
  json : Json,
) -> PortNetworkingMetrics raise RedfishError {
  {
    rx_frames: read_field(json, "RXFrames", model_integer),
    tx_frames: read_field(json, "TXFrames", model_integer),
    rx_broadcast_frames: read_field(json, "RXBroadcastFrames", model_integer),
    tx_broadcast_frames: read_field(json, "TXBroadcastFrames", model_integer),
    rx_unicast_frames: read_field(json, "RXUnicastFrames", model_integer),
    tx_unicast_frames: read_field(json, "TXUnicastFrames", model_integer),
    rx_multicast_frames: read_field(json, "RXMulticastFrames", model_integer),
    tx_multicast_frames: read_field(json, "TXMulticastFrames", model_integer),
    rx_discards: read_field(json, "RXDiscards", model_integer),
    tx_discards: read_field(json, "TXDiscards", model_integer),
    rx_fcs_errors: read_field(json, "RXFCSErrors", model_integer),
  }
}

///|
/// Decodes already-reported networking counters without another port request.
pub fn PortMetrics::networking(
  self : PortMetrics,
) -> Field[PortNetworkingMetrics] raise RedfishError {
  read_field(self.resource.json, "Networking", parse_port_networking_metrics)
}
