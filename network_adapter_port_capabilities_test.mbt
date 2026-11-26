///|
test "saved adapter keeps aggregation settings separate from splitting limits" {
  let adapter = @moonredfish.parse_resource("/redfish/v1/Chassis/demo/NetworkAdapters/A", {
    "PortAggregation": {
      "AggregationEnabled": false, "ConfiguredAggregatedPorts": 0,
      "ConfiguredPhysicalPortsPerAggregation": 2, "TotalPhysicalPorts": 8,
    },
    "PortSplitting": { "MaximumSubports": 16, "MaximumSubportsPerPort": 4 },
  }).network_adapter()
  guard adapter.port_aggregation() is Value(a) && adapter.port_splitting() is Value(s) else {
    fail("expected two adapter reports")
  }
  assert_true(a.aggregation_enabled is Value(false) && a.configured_aggregated_ports is Value(0L))
  assert_true(a.configured_physical_ports_per_aggregation is Value(2L) && a.total_physical_ports is Value(8L))
  assert_true(s.maximum_subports is Value(16L) && s.maximum_subports_per_port is Value(4L))
}

///|
test "saved adapter retains nested nulls, missing fields and empty objects" {
  let uri = "/redfish/v1/Chassis/demo/NetworkAdapters/A"
  let partial = @moonredfish.parse_resource(uri, {
    "PortAggregation": { "AggregationEnabled": null, "ConfiguredAggregatedPorts": null },
    "PortSplitting": { "MaximumSubports": 0, "MaximumSubportsPerPort": null },
  }).network_adapter()
  guard partial.port_aggregation() is Value(a) && partial.port_splitting() is Value(s) else {
    fail("expected partial adapter reports")
  }
  assert_true(a.aggregation_enabled is Null && a.configured_aggregated_ports is Null)
  assert_true(a.total_physical_ports is Missing && a.configured_physical_ports_per_aggregation is Missing)
  assert_true(s.maximum_subports is Value(0L) && s.maximum_subports_per_port is Null)
  let empty = @moonredfish.parse_resource(uri, { "PortAggregation": {}, "PortSplitting": {} }).network_adapter()
  guard empty.port_aggregation() is Value(ea) && empty.port_splitting() is Value(es) else {
    fail("expected empty adapter reports")
  }
  assert_true(ea.aggregation_enabled is Missing && es.maximum_subports is Missing)
  let unset = @moonredfish.parse_resource(uri, { "PortSplitting": null }).network_adapter()
  assert_true(unset.port_aggregation() is Missing && unset.port_splitting() is Null)
  let other = @moonredfish.parse_resource(uri, { "PortAggregation": null }).network_adapter()
  assert_true(other.port_aggregation() is Null && other.port_splitting() is Missing)
}
