///|
/// Selected placement-related capabilities as reported for one NVMe controller.
pub struct StorageControllerNvmePlacementCapabilities {
  reports_namespace_granularity : Field[Bool]
  supports_nvm_sets : Field[Bool]
  supports_endurance_groups : Field[Bool]
}

///|
/// Returns the reported limit, not a count of currently attached namespaces.
pub fn StorageController::nvme_max_attached_namespaces(
  self : StorageController,
) -> Field[UInt64] raise RedfishError {
  nested_field(self.resource.json, "NVMeControllerProperties", "MaxAttachedNamespaces", model_unsigned)
}

///|
/// Reads selected capabilities without resolving attachments or groups.
pub fn StorageController::nvme_placement_capabilities(
  self : StorageController,
) -> Field[StorageControllerNvmePlacementCapabilities] raise RedfishError {
  nested_field(
    self.resource.json, "NVMeControllerProperties", "NVMeControllerAttributes",
    value => {
      {
        reports_namespace_granularity: read_field(value, "ReportsNamespaceGranularity", bool_value),
        supports_nvm_sets: read_field(value, "SupportsNVMSets", bool_value),
        supports_endurance_groups: read_field(value, "SupportsEnduranceGroups", bool_value),
      }
    },
  )
}
