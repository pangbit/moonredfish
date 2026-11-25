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

///|
/// Reported PCIe reliability counts, separate from traffic and drop counts.
pub struct PortPCIeErrors {
  correctable_error_count : Field[Int64]
  non_fatal_error_count : Field[Int64]
  fatal_error_count : Field[Int64]
  bad_dllp_count : Field[Int64]
  bad_tlp_count : Field[Int64]
  flow_control_timeout_errors : Field[Int64]
  l0_to_recovery_count : Field[Int64]
  nak_received_count : Field[Int64]
  nak_sent_count : Field[Int64]
  replay_count : Field[Int64]
  replay_rollover_count : Field[Int64]
  unsupported_request_count : Field[Int64]
}

///|
fn parse_port_pcie_errors(json : Json) -> PortPCIeErrors raise RedfishError {
  {
    correctable_error_count: read_field(json, "CorrectableErrorCount", model_integer),
    non_fatal_error_count: read_field(json, "NonFatalErrorCount", model_integer),
    fatal_error_count: read_field(json, "FatalErrorCount", model_integer),
    bad_dllp_count: read_field(json, "BadDLLPCount", model_integer),
    bad_tlp_count: read_field(json, "BadTLPCount", model_integer),
    flow_control_timeout_errors: read_field(json, "FlowControlTimeoutErrors", model_integer),
    l0_to_recovery_count: read_field(json, "L0ToRecoveryCount", model_integer),
    nak_received_count: read_field(json, "NAKReceivedCount", model_integer),
    nak_sent_count: read_field(json, "NAKSentCount", model_integer),
    replay_count: read_field(json, "ReplayCount", model_integer),
    replay_rollover_count: read_field(json, "ReplayRolloverCount", model_integer),
    unsupported_request_count: read_field(json, "UnsupportedRequestCount", model_integer),
  }
}

///|
/// Decodes this port's already reported PCIe error categories without I/O.
pub fn PortMetrics::pcie_errors(
  self : PortMetrics,
) -> Field[PortPCIeErrors] raise RedfishError {
  read_field(self.resource.json, "PCIeErrors", parse_port_pcie_errors)
}
