///|
/// Reported adapter, host-bus and NC-SI measurements, without computed rates.
pub struct NetworkAdapterMetrics {
  resource : Resource
  cpu_core_percent : Field[Double]
  host_bus_rx_percent : Field[Double]
  host_bus_tx_percent : Field[Double]
  rx_bytes : Field[Int64]
  tx_bytes : Field[Int64]
  rx_unicast_frames : Field[Int64]
  tx_unicast_frames : Field[Int64]
  rx_multicast_frames : Field[Int64]
  tx_multicast_frames : Field[Int64]
  ncsi_rx_bytes : Field[Int64]
  ncsi_tx_bytes : Field[Int64]
  ncsi_rx_frames : Field[Int64]
  ncsi_tx_frames : Field[Int64]
}

///|
/// Decodes reported utilization and exact adapter traffic counters.
pub fn Resource::network_adapter_metrics(
  self : Resource,
) -> NetworkAdapterMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    cpu_core_percent: read_field(json, "CPUCorePercent", number_value),
    host_bus_rx_percent: read_field(json, "HostBusRXPercent", number_value),
    host_bus_tx_percent: read_field(json, "HostBusTXPercent", number_value),
    rx_bytes: read_field(json, "RXBytes", model_integer),
    tx_bytes: read_field(json, "TXBytes", model_integer),
    rx_unicast_frames: read_field(json, "RXUnicastFrames", model_integer),
    tx_unicast_frames: read_field(json, "TXUnicastFrames", model_integer),
    rx_multicast_frames: read_field(json, "RXMulticastFrames", model_integer),
    tx_multicast_frames: read_field(json, "TXMulticastFrames", model_integer),
    ncsi_rx_bytes: read_field(json, "NCSIRXBytes", model_integer),
    ncsi_tx_bytes: read_field(json, "NCSITXBytes", model_integer),
    ncsi_rx_frames: read_field(json, "NCSIRXFrames", model_integer),
    ncsi_tx_frames: read_field(json, "NCSITXFrames", model_integer),
  }
}

///|
/// Reads an already-known NetworkAdapterMetrics resource URI.
pub async fn Client::get_network_adapter_metrics(
  self : Client,
  path : String,
) -> NetworkAdapterMetrics {
  self.get(path).network_adapter_metrics()
}

///|
/// Reads only this adapter's declared metrics or already expanded result.
pub async fn NetworkAdapter::metrics(
  self : NetworkAdapter,
  client : Client,
) -> Field[NetworkAdapterMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::network_adapter_metrics,
  )
}
