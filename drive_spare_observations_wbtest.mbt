///|
async test "drive spare metadata never invents a volume's dedicated-spare membership" {
  let drive_uri = "/redfish/v1/Chassis/rack/Drives/B"
  let volume_uri = "/redfish/v1/Systems/node/Storage/array/Volumes/A"
  let archive = Client::from_inventory(
    Map([
      (
        drive_uri,
        {
          "HotspareType": "Dedicated",
          "StatusIndicator": "VendorStandby",
          "Status": { "Health": "Warning" },
        },
      ),
      (volume_uri, { "RAIDType": "RAID1" }),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, path, headers, budget) => {
      seen.push(path)
      (archive.resource_get)(c, path, headers, budget)
    },
  }
  let drive = client.get(drive_uri).drive()
  assert_eq(drive.hot_spare_type().value(), Some("Dedicated"))
  assert_eq(drive.status_indicator().value(), Some("VendorStandby"))
  assert_eq(drive.status.value().unwrap().health.value(), Some("Warning"))
  let volume = client.get(volume_uri).volume()
  let spares = volume.dedicated_spare_drives(client)
  assert_eq(spares.items.value().unwrap_or([]).length(), 0)
  assert_eq(spares.failures.length(), 0)
  assert_eq(seen, [drive_uri, volume_uri])
}

///|
test "spare type and health do not supply a missing or null status indicator" {
  let uri = "/redfish/v1/Chassis/rack/Drives/B"
  let missing = parse_resource(uri, {
    "HotspareType": "Global",
    "Status": { "Health": "OK" },
  }).drive()
  let unset = parse_resource(uri, {
    "HotspareType": null,
    "StatusIndicator": null,
  }).drive()
  let empty = parse_resource(uri, { "StatusIndicator": "" }).drive()
  assert_true(missing.status_indicator() is Missing)
  assert_eq(missing.hot_spare_type().value(), Some("Global"))
  assert_true(unset.hot_spare_type() is Null && unset.status_indicator() is Null)
  assert_true(empty.hot_spare_type() is Missing)
  assert_eq(empty.status_indicator().value(), Some(""))
}

///|
test "drive locator reports and captured removal readiness remain independent" {
  let uri = "/redfish/v1/Drives/demo"
  let mixed = parse_resource(uri, {
    "LocationIndicatorActive": false, "IndicatorLED": "Blinking", "ReadyToRemove": true,
  }).drive()
  assert_true(mixed.location_indicator_active() is Value(false))
  assert_true(mixed.indicator_led() is Value("Blinking") && mixed.ready_to_remove() is Value(true))
  let newer = parse_resource(uri, { "LocationIndicatorActive": true, "ReadyToRemove": false }).drive()
  assert_true(newer.location_indicator_active() is Value(true) && newer.ready_to_remove() is Value(false))
  assert_true(newer.indicator_led() is Missing)
  let old = parse_resource(uri, { "IndicatorLED": "FutureMode" }).drive()
  assert_true(old.indicator_led() is Value("FutureMode"))
  assert_true(old.location_indicator_active() is Missing && old.ready_to_remove() is Missing)
  let unset = parse_resource(uri, {
    "LocationIndicatorActive": null, "IndicatorLED": null, "ReadyToRemove": null,
  }).drive()
  assert_true(unset.location_indicator_active() is Null && unset.indicator_led() is Null)
  assert_true(unset.ready_to_remove() is Null)
  let status = parse_resource(uri, { "StatusIndicator": "OK", "ReadyToRemove": true }).drive()
  assert_true(status.location_indicator_active() is Missing && status.indicator_led() is Missing)
  assert_true(status.status_indicator() is Value("OK") && status.ready_to_remove() is Value(true))
}

///|
test "drive write-cache flag and spare replacement policy retain their reported values" {
  let uri = "/redfish/v1/Drives/demo"
  let disabled = parse_resource(uri, {
    "WriteCacheEnabled": false, "HotspareReplacementMode": "Revertible",
  }).drive()
  assert_true(disabled.write_cache_enabled() is Value(false))
  assert_true(disabled.hot_spare_replacement_mode() is Value("Revertible"))
  assert_true(disabled.hot_spare_type() is Missing)
  let future = parse_resource(uri, {
    "WriteCacheEnabled": true, "HotspareReplacementMode": "FuturePolicy",
  }).drive()
  assert_true(future.write_cache_enabled() is Value(true))
  assert_true(future.hot_spare_replacement_mode() is Value("FuturePolicy"))
  let cache_only = parse_resource(uri, { "WriteCacheEnabled": null, "HotspareType": "Dedicated" }).drive()
  assert_true(cache_only.write_cache_enabled() is Null && cache_only.hot_spare_replacement_mode() is Missing)
  let mode_only = parse_resource(uri, { "HotspareReplacementMode": null }).drive()
  assert_true(mode_only.write_cache_enabled() is Missing && mode_only.hot_spare_replacement_mode() is Null)
}
