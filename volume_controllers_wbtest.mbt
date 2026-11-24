///|
fn raid_controller_fixture(
  requests : Array[String],
) -> Client raise RedfishError {
  let owner = "/redfish/v1/Storage/demo/Volumes/raid"
  let disk = "/redfish/v1/Drives/"
  let ctl = "/redfish/v1/Storage/demo/Controllers/"
  let volume : Json = {
    "Id": "raid",
    "RAIDType": "RAID1",
    "Links": {
      "Drives": [
        { "@odata.id": @json.to_json(disk + "m2") },
        { "@odata.id": @json.to_json(disk + "m1") },
      ],
      "DedicatedSpareDrives": [{ "@odata.id": @json.to_json(disk + "s1") }],
      "Controllers": [
        { "@odata.id": @json.to_json(ctl + "7") },
        { "@odata.id": @json.to_json(ctl + "5") },
        { "@odata.id": @json.to_json(ctl + "2") },
      ],
    },
  }
  drive_volume_fixture(
    Map([
      (owner, (200, volume.stringify())),
      (
        disk + "m2",
        (
          200, "{\"Id\":\"m2\",\"CapacityBytes\":134217728,\"BlockSizeBytes\":4096}",
        ),
      ),
      (
        disk + "m1",
        (
          200, "{\"Id\":\"m1\",\"CapacityBytes\":268435456,\"BlockSizeBytes\":4096}",
        ),
      ),
      (
        disk + "s1",
        (
          200, "{\"Id\":\"s1\",\"CapacityBytes\":536870912,\"BlockSizeBytes\":4096}",
        ),
      ),
      (
        ctl + "7",
        (
          200, "{\"Id\":\"7\",\"Model\":\"Demo-A\",\"FirmwareVersion\":\"2.4\",\"Status\":{\"State\":\"Enabled\",\"Health\":\"OK\",\"HealthRollup\":\"Warning\"}}",
        ),
      ),
      (ctl + "5", (404, "{}")),
      (
        ctl + "2",
        (
          200, "{\"Id\":\"2\",\"Model\":\"Demo-B\",\"FirmwareVersion\":\"1.8\",\"Status\":{\"State\":\"Enabled\",\"Health\":\"Warning\",\"HealthRollup\":\"Warning\"}}",
        ),
      ),
    ]),
    requests,
  )
}

///|
async test "a RAID inventory retains the readable controllers and both drive roles" {
  let owner = "/redfish/v1/Storage/demo/Volumes/raid"
  let disk = "/redfish/v1/Drives/"
  let ctl = "/redfish/v1/Storage/demo/Controllers/"
  let requests = []
  let client = raid_controller_fixture(requests)
  let volume = client.get(owner).volume()
  assert_eq(volume.raid_type.value(), Some("RAID1"))
  let result = volume.controllers(client)
  guard result.items is Value([first, last]) else {
    fail("expected two readable controllers")
  }
  for
    (c, id, model, fw, health) in [
      (first, "7", "Demo-A", "2.4", "OK"),
      (last, "2", "Demo-B", "1.8", "Warning"),
    ] {
    assert_eq(c.resource.uri, ctl + id)
    assert_eq(c.resource.id, Some(id))
    assert_eq(c.model.value(), Some(model))
    assert_eq(c.firmware_version.value(), Some(fw))
    guard c.status is Value(status) else { fail("missing controller status") }
    assert_eq(status.health.value(), Some(health))
    assert_eq(status.state.value(), Some("Enabled"))
    assert_eq(status.health_rollup.value(), Some("Warning"))
  }
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(ctl + "5") is Some(HttpStatus(404)))
  assert_eq(requests, [owner, ctl + "7", ctl + "5", ctl + "2"])
  requests.clear()
  assert_volume_drive_role(
    volume.drives(client),
    [("m2", 134217728.0), ("m1", 268435456.0)],
    None,
  )
  assert_volume_drive_role(
    volume.dedicated_spare_drives(client),
    [("s1", 536870912.0)],
    None,
  )
  assert_eq(requests, [disk + "m2", disk + "m1", disk + "s1"])
  requests.clear()
  try client.volume_controllers(volume.resource) catch {
    HttpStatus(404) => ()
    error => raise error
  } noraise {
    _ => fail("expected the strict reader to stop at the missing controller")
  }
  assert_eq(requests, [ctl + "7", ctl + "5"])
}

///|
async test "missing and empty controller links make no requests" {
  let requests = []
  let client = raid_controller_fixture(requests)
  let cases : Array[Json] = [
    { "Links": { "Drives": [{ "@odata.id": "/redfish/v1/Drives/m2" }] } },
    { "Links": { "Controllers": [] } },
  ]
  for i, body in cases {
    let volume = parse_resource("/redfish/v1/Storage/demo/Volumes/raid", body).volume()
    let strict = client.volume_controllers(volume.resource)
    if i == 0 {
      assert_true(strict is Missing)
    } else {
      assert_true(strict is Value([]))
    }
    let result = volume.controllers(client)
    assert_true(result.items is Null)
    assert_true(result.failures.is_empty())
  }
  assert_true(requests.is_empty())
}

///|
test "controller model and firmware preserve reported presence" {
  let uri = "/redfish/v1/Storage/demo/Controllers/7"
  let absent = parse_resource(uri, {}).storage_controller()
  assert_true(absent.model is Missing)
  assert_true(absent.firmware_version is Missing)
  assert_true(absent.status is Missing)
  let controller = parse_resource(uri, {
    "Model": null,
    "FirmwareVersion": null,
    "Status": {},
  }).storage_controller()
  assert_true(controller.model is Null)
  assert_true(controller.firmware_version is Null)
  guard controller.status is Value(health) else {
    fail("expected status object")
  }
  assert_true(health.health is Missing)
}
