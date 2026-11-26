///|
async test "volume consistency groups keep readable members in order and stop at the groups" {
  let owner = "/redfish/v1/Storage/array/Disks/73"
  let base = "/redfish/v1/StorageServices/site/ConsistencyGroups/"
  let first = base + "9"
  let missing = base + "unavailable"
  let last = base + "2"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let volume = parse_resource(owner, {
    "Links": {
      "ConsistencyGroups": [link(first), link(missing), link(last)],
      "StorageGroups": [link("/redfish/v1/Storage/array/AccessSets/B")],
    },
  }).volume()
  let ledger : Json = {
    "Id": "9",
    "ConsistencyType": "ApplicationConsistent",
    "Status": { "State": "Enabled", "Health": "OK", "HealthRollup": "Critical" },
    "Volumes": [link(owner)],
  }
  let archive : Json = { "Id": "2", "ConsistencyType": "CrashConsistent" }
  let reads = []
  let client = drive_volume_fixture(
    Map([
      (first, (200, ledger.stringify())),
      (missing, (404, "{}")),
      (last, (200, archive.stringify())),
    ]),
    reads,
  )
  assert_eq(
    volume.consistency_group_uris().value(),
    Some([first, missing, last]),
  )
  assert_true(reads.is_empty())
  let result = volume.consistency_groups(client)
  guard result.items is Value([a, b]) else {
    fail("expected two readable groups")
  }
  assert_eq([a.resource.uri, b.resource.uri], [first, last])
  assert_eq(a.consistency_type.value(), Some("ApplicationConsistent"))
  assert_eq(b.consistency_type.value(), Some("CrashConsistent"))
  guard a.status is Value(status) else { fail("expected group 9 status") }
  assert_true(status.state is Value("Enabled") && status.health is Value("OK"))
  assert_true(status.health_rollup is Value("Critical") && b.status is Missing)
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [first, missing, last])
}

///|
async test "missing, null and empty declarations make no consistency group requests" {
  let owner = "/redfish/v1/Storage/array/Disks/09"
  let absent = parse_resource(owner, {
    "Links": {
      "StorageGroups": [
        { "@odata.id": "/redfish/v1/Storage/array/AccessSets/B" },
      ],
    },
  }).volume()
  let unset = parse_resource(owner, { "Links": { "ConsistencyGroups": null } }).volume()
  let empty = parse_resource(owner, { "Links": { "ConsistencyGroups": [] } }).volume()
  assert_true(absent.consistency_group_uris() is Missing)
  assert_true(unset.consistency_group_uris() is Null)
  assert_true(empty.consistency_group_uris() is Value([]))
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  for volume in [absent, unset, empty] {
    let groups = volume.consistency_groups(client)
    assert_true(groups.items is Null && groups.failures.is_empty())
  }
  assert_true(reads.is_empty())
}

///|
async test "a consistency group reads only its declared volumes and retains a middle 404" {
  let owner = "/redfish/v1/StorageServices/site/ConsistencyGroups/9"
  let base = "/redfish/v1/Storage/array/Disks/"
  let first = base + "73"
  let missing = base + "unavailable"
  let last = base + "09"
  let link = fn(uri : String) -> Json { { "@odata.id": Json::string(uri) } }
  let group = parse_resource(owner, {
    "Volumes": [link(first), link(missing), link(last)],
  }).consistency_group()
  let first_body : Json = {
    "Id": "73",
    "Links": { "ConsistencyGroups": [link(owner)] },
  }
  let last_body : Json = { "Id": "09" }
  let reads = []
  let client = drive_volume_fixture(
    Map([
      (first, (200, first_body.stringify())),
      (missing, (404, "{}")),
      (last, (200, last_body.stringify())),
    ]),
    reads,
  )
  assert_eq(group.volume_uris().value(), Some([first, missing, last]))
  assert_true(reads.is_empty())
  let result = group.volumes(client)
  guard result.items is Value([a, b]) else {
    fail("expected two readable volumes")
  }
  assert_eq([a.resource.id, b.resource.id], [Some("73"), Some("09")])
  assert_eq(result.failures.length(), 1)
  assert_true(result.failures.get(missing) is Some(HttpStatus(404)))
  assert_eq(reads, [first, missing, last])
}

///|
async test "missing, null and empty volume lists on a consistency group make no reads" {
  let uri = "/redfish/v1/StorageServices/site/ConsistencyGroups/2"
  let absent = parse_resource(uri, {}).consistency_group()
  let unset = parse_resource(uri, { "Volumes": null }).consistency_group()
  let empty = parse_resource(uri, { "Volumes": [] }).consistency_group()
  assert_true(absent.volume_uris() is Missing)
  assert_true(unset.volume_uris() is Null)
  assert_true(empty.volume_uris() is Value([]))
  let reads = []
  let client = drive_volume_fixture(Map([]), reads)
  for group in [absent, unset, empty] {
    let volumes = group.volumes(client)
    assert_true(volumes.items is Null && volumes.failures.is_empty())
  }
  assert_true(reads.is_empty())
}

///|
test "group consistency type preserves missing and null" {
  let uri = "/redfish/v1/StorageServices/site/ConsistencyGroups/9"
  assert_true(
    parse_resource(uri, {}).consistency_group().consistency_type is Missing,
  )
  assert_true(
    parse_resource(uri, { "ConsistencyType": null }).consistency_group().consistency_type
    is Null,
  )
}

///|
test "consistency group replica info reads only the group's reported role and current state" {
  let uri = "/redfish/v1/StorageServices/site/ConsistencyGroups/9"
  let group = parse_resource(uri, {
    "ReplicaInfo": {
      "ReplicaRole": "Target",
      "ReplicaType": "Mirror",
      "ReplicaState": "Suspended",
      "RequestedReplicaState": "Synchronized",
      "SourceReplica": {
        "@odata.id": "/redfish/v1/StorageServices/other/ConsistencyGroups/source",
      },
    },
    "Volumes": [{ "@odata.id": "/redfish/v1/Storage/array/Disks/73" }],
  }).consistency_group()
  guard group.replica_info() is Value(info) else {
    fail("expected saved group replica info")
  }
  assert_true(info.role is Value("Target") && info.state is Value("Suspended"))
  assert_true(
    info.replica_type is Value("Mirror") &&
    info.requested_state is Value("Synchronized"),
  )
}

///|
test "a consistency group preserves missing replica info and independently reported fields" {
  let uri = "/redfish/v1/StorageServices/site/ConsistencyGroups/2"
  assert_true(
    parse_resource(uri, {}).consistency_group().replica_info() is Missing,
  )
  assert_true(
    parse_resource(uri, { "ReplicaInfo": null })
    .consistency_group()
    .replica_info()
    is Null,
  )
  let group = parse_resource(uri, {
    "ReplicaInfo": {
      "ReplicaRole": null,
      "PercentSynced": 100,
      "RequestedReplicaState": "Synchronized",
    },
  }).consistency_group()
  guard group.replica_info() is Value(info) else {
    fail("expected a saved ReplicaInfo object")
  }
  assert_true(info.role is Null && info.state is Missing)
}

///|
test "mixed replica group retains its reported percentage with no member captures" {
  let group = parse_resource(
    "/redfish/v1/StorageServices/site/ConsistencyGroups/mixed",
    {
      "ReplicaInfo": { "ReplicaState": "Mixed", "PercentSynced": 50 },
      "Volumes": [{ "@odata.id": "/redfish/v1/Storage/array/Disks/uncaptured" }],
    },
  ).consistency_group()
  guard group.replica_info() is Value(info) else {
    fail("expected saved group observations")
  }
  assert_true(info.state is Value("Mixed") && info.percent_synced is Value(50L))
  assert_true(info.sync_maintained is Missing)
}

///|
test "group status preserves field presence independently of replication and members" {
  let uri = "/redfish/v1/StorageServices/site/ConsistencyGroups/mixed"
  let mixed = parse_resource(uri, {
    "ReplicaInfo": { "ReplicaState": "Mixed", "PercentSynced": 50 },
    "Volumes": [{ "@odata.id": "/redfish/v1/Storage/array/Disks/snapshot" }],
  }).consistency_group()
  assert_true(mixed.status is Missing)
  assert_true(
    parse_resource(uri, { "Status": null }).consistency_group().status is Null,
  )
  let partial = parse_resource(uri, {
    "Status": { "State": "VendorState", "HealthRollup": null },
  }).consistency_group()
  guard partial.status is Value(status) else {
    fail("expected the reported status object")
  }
  assert_true(
    status.state is Value("VendorState") &&
    status.health is Missing &&
    status.health_rollup is Null,
  )
}
