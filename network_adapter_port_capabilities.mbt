///|
/// Reported aggregation settings and physical port count on a saved adapter.
pub struct PortAggregation {
  aggregation_enabled : Field[Bool]
  configured_aggregated_ports : Field[Int64]
  configured_physical_ports_per_aggregation : Field[Int64]
  total_physical_ports : Field[Int64]
}

///|
/// Reads the scalar aggregation fields on this adapter.
pub fn NetworkAdapter::port_aggregation(
  self : NetworkAdapter,
) -> Field[PortAggregation] raise RedfishError {
  read_field(self.resource.json, "PortAggregation", obj => {
    {
      aggregation_enabled: read_field(obj, "AggregationEnabled", bool_value),
      configured_aggregated_ports: read_field(obj, "ConfiguredAggregatedPorts", model_integer),
      configured_physical_ports_per_aggregation: read_field(obj, "ConfiguredPhysicalPortsPerAggregation", model_integer),
      total_physical_ports: read_field(obj, "TotalPhysicalPorts", model_integer),
    }
  })
}

///|
/// Reported subport limits for the adapter and for one physical port.
pub struct PortSplitting {
  maximum_subports : Field[Int64]
  maximum_subports_per_port : Field[Int64]
}

///|
/// Reads the scalar splitting fields on this adapter.
pub fn NetworkAdapter::port_splitting(
  self : NetworkAdapter,
) -> Field[PortSplitting] raise RedfishError {
  read_field(self.resource.json, "PortSplitting", obj => {
    {
      maximum_subports: read_field(obj, "MaximumSubports", model_integer),
      maximum_subports_per_port: read_field(obj, "MaximumSubportsPerPort", model_integer),
    }
  })
}
