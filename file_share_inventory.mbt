///|
/// Quota and capacity observations reported by one saved Swordfish file share.
pub struct FileShare {
  quota_type : Field[String]
  remaining_quota_bytes : Field[Int64]
  total_quota_bytes : Field[Int64]
  remaining_capacity_percent : Field[Int64]
}

///|
/// Reads the share's reported quota fields without opening the share.
pub fn Resource::file_share(self : Resource) -> FileShare raise RedfishError {
  let json = self.json
  {
    quota_type: read_field(json, "FileShareQuotaType", string_value),
    remaining_quota_bytes: read_field(json, "FileShareRemainingQuotaBytes", exact_capacity_byte_count),
    total_quota_bytes: read_field(json, "FileShareTotalQuotaBytes", exact_capacity_byte_count),
    remaining_capacity_percent: read_field(json, "RemainingCapacityPercent", model_integer),
  }
}

///|
/// Protocols, continuous availability support and replication reported by a saved share.
pub struct FileShareCapabilities {
  file_sharing_protocols : Field[Array[Field[String]]]
  continuous_availability_supported : Field[Bool]
  replication_enabled : Field[Bool]
}

///|
/// Reads the capability declarations on this share without inspecting a host or pool.
pub fn Resource::file_share_capabilities(
  self : Resource,
) -> FileShareCapabilities raise RedfishError {
  let json = self.json
  {
    file_sharing_protocols: read_array(json, "FileSharingProtocols", nullable_string_value),
    continuous_availability_supported: read_field(json, "CASupported", bool_value),
    replication_enabled: read_field(json, "ReplicationEnabled", bool_value),
  }
}

///|
/// Status and ordered low-space thresholds reported by one saved share.
pub struct FileShareHealth {
  status : Field[Health]
  low_space_warning_threshold_percents : Field[Array[Field[Int64]]]
}

///|
/// Reads the saved declarations without evaluating thresholds or fetching a file system.
pub fn Resource::file_share_health(self : Resource) -> FileShareHealth raise RedfishError {
  {
    status: read_field(self.json, "Status", parse_health),
    low_space_warning_threshold_percents: read_low_space_thresholds(self.json),
  }
}
