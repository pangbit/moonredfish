///|
/// Reported traffic and queue measurements of one function, not adapter totals.
pub struct NetworkDeviceFunctionMetrics {
  resource : Resource
  rx_bytes : Field[Int64]
  tx_bytes : Field[Int64]
  rx_frames : Field[Int64]
  tx_frames : Field[Int64]
  rx_unicast_frames : Field[Int64]
  tx_unicast_frames : Field[Int64]
  rx_multicast_frames : Field[Int64]
  tx_multicast_frames : Field[Int64]
  rx_avg_queue_depth_percent : Field[Double]
  tx_avg_queue_depth_percent : Field[Double]
  rx_queues_full : Field[Int64]
  tx_queues_full : Field[Int64]
  rx_queues_empty : Field[Bool]
  tx_queues_empty : Field[Bool]
}

///|
/// Decodes generic function measurements without protocol-specific interpretation.
pub fn Resource::network_device_function_metrics(
  self : Resource,
) -> NetworkDeviceFunctionMetrics raise RedfishError {
  let json = self.json
  {
    resource: self,
    rx_bytes: read_field(json, "RXBytes", model_integer),
    tx_bytes: read_field(json, "TXBytes", model_integer),
    rx_frames: read_field(json, "RXFrames", model_integer),
    tx_frames: read_field(json, "TXFrames", model_integer),
    rx_unicast_frames: read_field(json, "RXUnicastFrames", model_integer),
    tx_unicast_frames: read_field(json, "TXUnicastFrames", model_integer),
    rx_multicast_frames: read_field(json, "RXMulticastFrames", model_integer),
    tx_multicast_frames: read_field(json, "TXMulticastFrames", model_integer),
    rx_avg_queue_depth_percent: read_field(json, "RXAvgQueueDepthPercent", number_value),
    tx_avg_queue_depth_percent: read_field(json, "TXAvgQueueDepthPercent", number_value),
    rx_queues_full: read_field(json, "RXQueuesFull", model_integer),
    tx_queues_full: read_field(json, "TXQueuesFull", model_integer),
    rx_queues_empty: read_field(json, "RXQueuesEmpty", bool_value),
    tx_queues_empty: read_field(json, "TXQueuesEmpty", bool_value),
  }
}

///|
/// Reads a known NetworkDeviceFunctionMetrics resource URI.
pub async fn Client::get_network_device_function_metrics(
  self : Client,
  path : String,
) -> NetworkDeviceFunctionMetrics {
  self.get(path).network_device_function_metrics()
}

///|
/// Reads only this function's declared metrics.
pub async fn NetworkDeviceFunction::metrics(
  self : NetworkDeviceFunction,
  client : Client,
) -> Field[NetworkDeviceFunctionMetrics] {
  client.linked_inventory_singleton(
    self.resource,
    "Metrics",
    Resource::network_device_function_metrics,
  )
}
