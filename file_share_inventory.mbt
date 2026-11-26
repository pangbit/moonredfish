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
