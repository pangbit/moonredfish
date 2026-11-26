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
