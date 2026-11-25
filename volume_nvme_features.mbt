///|
/// Reported capabilities belonging to a volume's own namespace feature object.
pub struct VolumeNvmeNamespaceFeatures {
  supports_atomic_transaction_size : Field[Bool]
  supports_deallocated_or_unwritten_lb_error : Field[Bool]
  supports_io_performance_hints : Field[Bool]
  supports_nguid_reuse : Field[Bool]
  supports_thin_provisioning : Field[Bool]
}

///|
/// Reads a capability report without treating any flag as current configuration.
pub fn Volume::nvme_namespace_features(
  self : Volume,
) -> Field[VolumeNvmeNamespaceFeatures] raise RedfishError {
  nested_field(self.resource.json, "NVMeNamespaceProperties", "NamespaceFeatures", value => {
    {
      supports_atomic_transaction_size: read_field(value, "SupportsAtomicTransactionSize", bool_value),
      supports_deallocated_or_unwritten_lb_error: read_field(value, "SupportsDeallocatedOrUnwrittenLBError", bool_value),
      supports_io_performance_hints: read_field(value, "SupportsIOPerformanceHints", bool_value),
      supports_nguid_reuse: read_field(value, "SupportsNGUIDReuse", bool_value),
      supports_thin_provisioning: read_field(value, "SupportsThinProvisioning", bool_value),
    }
  })
}
