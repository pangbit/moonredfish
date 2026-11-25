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

///|
/// Reported byte sizes from the current LBA format, not a capability list.
pub struct VolumeNvmeLbaFormat {
  data_size_bytes : Field[Int64]
  metadata_size_bytes : Field[Int64]
}

///|
/// Reads the explicitly supplied active LBA format without selecting a format.
pub fn Volume::nvme_active_lba_format(
  self : Volume,
) -> Field[VolumeNvmeLbaFormat] raise RedfishError {
  nested_field(self.resource.json, "NVMeNamespaceProperties", "LBAFormat", value => {
    {
      data_size_bytes: read_field(value, "LBADataSizeBytes", model_integer),
      metadata_size_bytes: read_field(value, "LBAMetadataSizeBytes", model_integer),
    }
  })
}

///|
/// Returns the volume's reported numeric ANA group identifier, scoped to its owner.
pub fn Volume::ana_group_id(self : Volume) -> Field[Double] raise RedfishError {
  nested_field(self.resource.json, "ALUA", "ANAGroupId", number_value)
}
