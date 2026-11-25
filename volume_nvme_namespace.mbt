///|
/// Selected observations for the owning volume's NVMe namespace.
pub struct VolumeNvmeNamespaceInfo {
  namespace_id : Field[String]
  namespace_type : Field[String]
  legacy_type : Field[String]
  nvme_version : Field[String]
  is_shareable : Field[Bool]
}

///|
/// Reads scoped namespace metadata without implying a durable global identity.
pub fn Volume::nvme_namespace_info(
  self : Volume,
) -> Field[VolumeNvmeNamespaceInfo] raise RedfishError {
  read_field(self.resource.json, "NVMeNamespaceProperties", value => {
    {
      namespace_id: read_field(value, "NamespaceId", string_value),
      namespace_type: read_field(value, "NamespaceType", string_value),
      legacy_type: read_field(value, "Type", string_value),
      nvme_version: read_field(value, "NVMeVersion", string_value),
      is_shareable: read_field(value, "IsShareable", bool_value),
    }
  })
}
