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
