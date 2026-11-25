///|
/// Reported PCIe transaction traffic and drop counters for one port.
pub struct PortPCIeMetrics {
  outbound_completion_tlp_bytes : Field[Int64]
  outbound_completion_tlp_count : Field[Int64]
  outbound_read_tlp_bytes : Field[Int64]
  outbound_read_tlp_count : Field[Int64]
  outbound_write_tlp_bytes : Field[Int64]
  outbound_write_tlp_count : Field[Int64]
  completion_credit_exhaustion_drops : Field[Int64]
  np_credit_exhaustion_drops : Field[Int64]
  tag_unavailability_drops : Field[Int64]
}

///|
fn parse_port_pcie_metrics(json : Json) -> PortPCIeMetrics raise RedfishError {
  {
    outbound_completion_tlp_bytes: read_field(json, "OutboundCompletionTLPBytes", model_integer),
    outbound_completion_tlp_count: read_field(json, "OutboundCompletionTLPCount", model_integer),
    outbound_read_tlp_bytes: read_field(json, "OutboundReadTLPBytes", model_integer),
    outbound_read_tlp_count: read_field(json, "OutboundReadTLPCount", model_integer),
    outbound_write_tlp_bytes: read_field(json, "OutboundWriteTLPBytes", model_integer),
    outbound_write_tlp_count: read_field(json, "OutboundWriteTLPCount", model_integer),
    completion_credit_exhaustion_drops: read_field(json, "CompletionCreditExhaustionDrops", model_integer),
    np_credit_exhaustion_drops: read_field(json, "NPCreditExhaustionDrops", model_integer),
    tag_unavailability_drops: read_field(json, "TagUnavailabilityDrops", model_integer),
  }
}

///|
/// Decodes already reported PCIe port counters without another request.
pub fn PortMetrics::pcie_metrics(
  self : PortMetrics,
) -> Field[PortPCIeMetrics] raise RedfishError {
  read_field(self.resource.json, "PCIeMetrics", parse_port_pcie_metrics)
}
