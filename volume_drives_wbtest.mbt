///|
fn assert_volume_drive_role(
  result : TypedCollection[Drive],
  expected : Array[(String, Double)],
  missing_uri : String?,
) -> Unit raise {
  guard result.items is Value(drives) else { fail("expected readable drives") }
  assert_eq(drives.length(), expected.length())
  for i, drive in drives {
    let (id, capacity) = expected[i]
    assert_eq(drive.resource.id, Some(id))
    assert_eq(drive.resource.uri, "/redfish/v1/Drives/" + id)
    assert_eq(drive.capacity_bytes.value(), Some(capacity))
    assert_eq(drive.block_size_bytes().value(), Some(4096L))
  }
  match missing_uri {
    Some(uri) => {
      assert_eq(result.failures.length(), 1)
      assert_true(result.failures.get(uri) is Some(HttpStatus(404)))
    }
    None => assert_true(result.failures.is_empty())
  }
}

///|
async test "a RAID volume inventories members and dedicated spares independently and links back" {
  let owner = "/redfish/v1/Storage/demo/Volumes/raid"
  let base = "/redfish/v1/Drives/"
  let members : Array[(String, Double)] = [
    ("m3", 268435456.0),
    ("m1", 134217728.0),
    ("m2", 134217728.0),
  ]
  let spares : Array[(String, Double)] = [
    ("s2", 268435456.0),
    ("s1", 536870912.0),
  ]
  let links = (disks : Array[(String, Double)]) => {
    @json.to_json(
      disks.map(disk => ({ "@odata.id": @json.to_json(base + disk.0) } : Json)),
    )
  }
  let body : Json = {
    "Id": "raid",
    "RAIDType": "RAID5",
    "Links": { "Drives": links(members), "DedicatedSpareDrives": links(spares) },
  }
  for missing in ["m1", "s2"] {
    let requests = []
    let replies = Map([(owner, (200, body.stringify()))])
    for disk in members + spares {
      let (id, capacity) = disk
      let drive : Json = {
        "Id": @json.to_json(id),
        "CapacityBytes": @json.to_json(capacity),
        "BlockSizeBytes": 4096,
        "Links": { "Volumes": [{ "@odata.id": @json.to_json(owner) }] },
      }
      replies[base + id] = if id == missing {
        (404, "{}")
      } else {
        (200, drive.stringify())
      }
    }
    let client = drive_volume_fixture(replies, requests)
    let volume = client.get(owner).volume()
    assert_eq(volume.raid_type.value(), Some("RAID5"))
    let member_failure = missing == "m1"
    let missing_uri = base + missing
    let member_result = volume.drives(client)
    assert_volume_drive_role(
      member_result,
      members.filter(disk => disk.0 != missing),
      if member_failure {
        Some(missing_uri)
      } else {
        None
      },
    )
    assert_eq(requests, [owner, base + "m3", base + "m1", base + "m2"])
    requests.clear()
    let spare_result = volume.dedicated_spare_drives(client)
    assert_volume_drive_role(
      spare_result,
      spares.filter(disk => disk.0 != missing),
      if member_failure {
        None
      } else {
        Some(missing_uri)
      },
    )
    assert_eq(requests, [base + "s2", base + "s1"])
    requests.clear()
    let healthy = if member_failure { spare_result } else { member_result }
    guard healthy.items is Value([first, ..]) else {
      fail("expected a healthy drive")
    }
    let back = first.volumes(client)
    guard back.items is Value([original]) else {
      fail("expected the originating volume")
    }
    assert_eq(original.resource.uri, owner)
    assert_true(back.failures.is_empty())
    assert_eq(requests, [owner])
    requests.clear()
    try {
      if member_failure {
        client.volume_drives(volume.resource)
      } else {
        client.volume_dedicated_spare_drives(volume.resource)
      }
    } catch {
      HttpStatus(404) => ()
      error => raise error
    } noraise {
      _ => fail("expected strict navigation to stop at the missing drive")
    }
    assert_eq(
      requests,
      if member_failure {
        [base + "m3", missing_uri]
      } else {
        [missing_uri]
      },
    )
    requests.clear()
    let (other, expected) = if member_failure {
      (client.volume_dedicated_spare_drives(volume.resource), spares)
    } else {
      (client.volume_drives(volume.resource), members)
    }
    guard other is Value(drives) else { fail("expected the healthy role") }
    let expected_uris = expected.map(disk => base + disk.0)
    assert_eq(drives.map(drive => drive.resource.uri), expected_uris)
    assert_eq(requests, expected_uris)
  }
}

///|
async test "missing and empty volume roles are independent and issue no GETs" {
  let requests = []
  let client = drive_volume_fixture(Map([]), requests)
  let cases : Array[(Json, Bool, Bool)] = [
    ({}, false, false),
    ({ "Links": { "Drives": [] } }, true, false),
    ({ "Links": { "DedicatedSpareDrives": [] } }, false, true),
    ({ "Links": { "Drives": [], "DedicatedSpareDrives": [] } }, true, true),
  ]
  for (body, members_empty, spares_empty) in cases {
    let volume = parse_resource("/redfish/v1/Storage/demo/Volumes/raid", body).volume()
    for
      (strict, empty) in [
        (client.volume_drives(volume.resource), members_empty),
        (client.volume_dedicated_spare_drives(volume.resource), spares_empty),
      ] {
      if empty {
        assert_true(strict is Value([]))
      } else {
        assert_true(strict is Missing)
      }
    }
    for
      partial in [volume.drives(client), volume.dedicated_spare_drives(client)] {
      assert_true(partial.items is Null)
      assert_true(partial.failures.is_empty())
    }
  }
  assert_true(requests.is_empty())
}
