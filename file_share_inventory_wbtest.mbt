///|
test "file share reads exact quota bytes and an independent capacity percentage" {
  let wire = @json.parse(
    (
      #|{"FileShareQuotaType":"Hard","FileShareRemainingQuotaBytes":9007199254740993,
      #| "FileShareTotalQuotaBytes":9223372036854775807,"RemainingCapacityPercent":37}
    ),
    preserve_number_repr=true,
  )
  let share = parse_resource("/redfish/v1/StorageServices/demo/FileShares/A", wire).file_share()
  assert_true(share.quota_type is Value("Hard"))
  assert_eq(share.remaining_quota_bytes.value(), Some(9007199254740993L))
  assert_eq(share.total_quota_bytes.value(), Some(9223372036854775807L))
  assert_eq(share.remaining_capacity_percent.value(), Some(37L))
}

///|
test "file share quota fields preserve zero, null and absence independently" {
  let uri = "/redfish/v1/StorageServices/demo/FileShares/A"
  let partial = parse_resource(uri, {
    "FileShareQuotaType": "FutureQuota",
    "FileShareRemainingQuotaBytes": 0,
    "FileShareTotalQuotaBytes": null,
  }).file_share()
  assert_true(partial.quota_type is Value("FutureQuota"))
  assert_true(partial.remaining_quota_bytes is Value(0L))
  assert_true(partial.total_quota_bytes is Null && partial.remaining_capacity_percent is Missing)
  let other = parse_resource(uri, {
    "FileShareQuotaType": null, "FileShareTotalQuotaBytes": 0, "RemainingCapacityPercent": 0,
  }).file_share()
  assert_true(other.quota_type is Null && other.remaining_quota_bytes is Missing)
  assert_true(other.total_quota_bytes is Value(0L) && other.remaining_capacity_percent is Value(0L))
  let empty = parse_resource(uri, {
    "FileShareRemainingQuotaBytes": null, "RemainingCapacityPercent": null,
  }).file_share()
  assert_true(empty.quota_type is Missing && empty.remaining_quota_bytes is Null)
  assert_true(empty.total_quota_bytes is Missing && empty.remaining_capacity_percent is Null)
}

///|
test "saved share preserves protocol declarations and independent flags" {
  let share = parse_resource("/redfish/v1/StorageServices/demo/FileShares/A", {
    "FileSharingProtocols": ["NFSv4_1", "SMBv3_1_1", null, "FutureProtocol", "NFSv4_1"],
    "CASupported": false, "ReplicationEnabled": true,
  }).file_share_capabilities()
  assert_true(share.file_sharing_protocols is Value([
    Value("NFSv4_1"), Value("SMBv3_1_1"), Null, Value("FutureProtocol"), Value("NFSv4_1"),
  ]))
  assert_true(share.continuous_availability_supported is Value(false))
  assert_true(share.replication_enabled is Value(true))
  let smb = parse_resource("/redfish/v1/StorageServices/demo/FileShares/B", {
    "FileSharingProtocols": ["SMBv3_0"], "CASupported": true, "ReplicationEnabled": false,
  }).file_share_capabilities()
  assert_true(smb.continuous_availability_supported is Value(true) && smb.replication_enabled is Value(false))
}

///|
test "file share separates missing, null and empty protocol or flag declarations" {
  let p = "/redfish/v1/StorageServices/demo/FileShares/A"
  let empty = parse_resource(p, { "FileSharingProtocols": [], "CASupported": null }).file_share_capabilities()
  assert_true(empty.file_sharing_protocols is Value([]))
  assert_true(empty.continuous_availability_supported is Null && empty.replication_enabled is Missing)
  let unset = parse_resource(p, { "FileSharingProtocols": null, "ReplicationEnabled": null }).file_share_capabilities()
  assert_true(unset.file_sharing_protocols is Null)
  assert_true(unset.continuous_availability_supported is Missing && unset.replication_enabled is Null)
  let absent = parse_resource(p, {}).file_share_capabilities()
  assert_true(absent.file_sharing_protocols is Missing)
  let smb = parse_resource(p, { "FileSharingProtocols": ["SMBv3_1_1"] }).file_share_capabilities()
  assert_true(smb.continuous_availability_supported is Missing && smb.replication_enabled is Missing)
}

///|
test "file share preserves its own status and reported low-space thresholds in order" {
  let resource = parse_resource("/redfish/v1/StorageServices/demo/FileShares/A", {
    "Status": { "Health": "OK", "HealthRollup": "Warning", "State": "Enabled" },
    "LowSpaceWarningThresholdPercents": [50, null, 0, 25, 50],
    "RemainingCapacityPercent": 37,
  })
  let report = resource.file_share_health()
  guard report.status is Value(s) else { fail("expected saved share status") }
  assert_true(s.health is Value("OK") && s.health_rollup is Value("Warning"))
  assert_true(s.state is Value("Enabled"))
  assert_true(report.low_space_warning_threshold_percents is Value([
    Value(50L), Null, Value(0L), Value(25L), Value(50L),
  ]))
  assert_true(resource.file_share().remaining_capacity_percent is Value(37L))
}

///|
test "file share separates missing, null and empty status or threshold values" {
  let uri = "/redfish/v1/StorageServices/demo/FileShares/A"
  let empty = parse_resource(uri, { "Status": {}, "LowSpaceWarningThresholdPercents": [] }).file_share_health()
  guard empty.status is Value(status) else { fail("expected empty status object") }
  assert_true(status.health is Missing && status.health_rollup is Missing && status.state is Missing)
  assert_true(empty.low_space_warning_threshold_percents is Value([]))
  let partial = parse_resource(uri, { "Status": { "Health": null, "State": "FutureState" } }).file_share_health()
  guard partial.status is Value(s) else { fail("expected partial status") }
  assert_true(s.health is Null && s.health_rollup is Missing && s.state is Value("FutureState"))
  assert_true(partial.low_space_warning_threshold_percents is Missing)
  let unset = parse_resource(uri, { "Status": null, "LowSpaceWarningThresholdPercents": null }).file_share_health()
  assert_true(unset.status is Null && unset.low_space_warning_threshold_percents is Null)
  let missing = parse_resource(uri, { "RemainingCapacityPercent": 0 }).file_share_health()
  assert_true(missing.status is Missing && missing.low_space_warning_threshold_percents is Missing)
}
