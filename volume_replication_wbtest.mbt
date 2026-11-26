///|
async test "volume replica objects and remote URI strings are separate ordered observations" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let on_service = uri + "/archive"
  let off_service = "https://replica.example.invalid/redfish/v1/StorageServices/remote/Volumes/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "ReplicationEnabled": false,
          "ReplicaTargets@odata.count": 2,
          "ReplicaTargets": [{ "@odata.id": Json::string(on_service) }],
          "RemoteReplicaTargets": [Json::string(off_service), null, "", Json::string(off_service)],
        },
      ),
    ]),
  )
  let seen : Array[String] = []
  let client = {
    ..archive,
    resource_get: (c, request, headers, budget) => {
      seen.push(request)
      (archive.resource_get)(c, request, headers, budget)
    },
  }
  let volume = client.get(uri).volume()
  assert_eq(volume.replication_enabled().value(), Some(false))
  assert_eq(volume.replica_targets_count().value(), Some(2L))
  assert_eq(volume.replica_target_uris().value(), Some([on_service]))
  guard volume.remote_replica_target_uris() is Value([Value(first), Null, Value(""), Value(last)]) else {
    fail("expected ordered remote metadata with distinct null and empty text")
  }
  assert_eq([first, last], [off_service, off_service])
  assert_eq(seen, [uri])
}

///|
test "missing null and empty volume replica fields do not derive from each other" {
  let uri = "/redfish/v1/StorageServices/site/Volumes/B"
  let remote_only = parse_resource(uri, {
    "RemoteReplicaTargets": ["https://replica.example.invalid/replica"],
  }).volume()
  let unset = parse_resource(uri, {
    "ReplicationEnabled": null,
    "ReplicaTargets@odata.count": null,
    "ReplicaTargets": null,
    "RemoteReplicaTargets": null,
  }).volume()
  let empty = parse_resource(uri, {
    "ReplicationEnabled": false,
    "ReplicaTargets@odata.count": 0,
    "ReplicaTargets": [],
    "RemoteReplicaTargets": [],
  }).volume()
  assert_true(remote_only.replication_enabled() is Missing)
  assert_true(remote_only.replica_targets_count() is Missing)
  assert_true(remote_only.replica_target_uris() is Missing)
  assert_true(parse_resource(uri, {}).volume().remote_replica_target_uris() is Missing)
  assert_true(unset.replication_enabled() is Null)
  assert_true(unset.replica_targets_count() is Null)
  assert_true(unset.replica_target_uris() is Null)
  assert_true(unset.remote_replica_target_uris() is Null)
  assert_eq(empty.replication_enabled().value(), Some(false))
  assert_eq(empty.replica_targets_count().value(), Some(0L))
  assert_true(empty.replica_target_uris() is Value([]))
  assert_true(empty.remote_replica_target_uris() is Value([]))
}

///|
test "volume reads its reported replica state independently of the requested state" {
  let volume = parse_resource("/redfish/v1/Storage/array/Volumes/target", {
    "ReplicaInfo": {
      "ReplicaRole": "Target",
      "ReplicaState": "Unsynchronized",
      "RequestedReplicaState": "Synchronized",
      "SourceReplica": {
        "@odata.id": "/redfish/v1/Storage/second/Volumes/source",
      },
    },
  }).volume()
  guard volume.replica_info() is Value(info) else {
    fail("expected the inline replica observations")
  }
  assert_true(info.role is Value("Target"))
  assert_true(info.state is Value("Unsynchronized"))
}

///|
test "replica role and state retain presence and are never derived from progress" {
  let uri = "/redfish/v1/Storage/array/Volumes/target"
  assert_true(parse_resource(uri, {}).volume().replica_info() is Missing)
  assert_true(
    parse_resource(uri, { "ReplicaInfo": null }).volume().replica_info() is Null,
  )
  let progress = parse_resource(uri, {
    "ReplicaInfo": {
      "PercentSynced": 100,
      "RequestedReplicaState": "Synchronized",
    },
  }).volume()
  guard progress.replica_info() is Value(progress_info) else {
    fail("expected the reported ReplicaInfo object")
  }
  assert_true(progress_info.role is Missing && progress_info.state is Missing)
  let partial = parse_resource(uri, {
    "ReplicaInfo": { "ReplicaRole": null, "ReplicaState": "VendorState" },
  }).volume()
  guard partial.replica_info() is Value(partial_info) else {
    fail("expected the independent field states")
  }
  assert_true(
    partial_info.role is Null && partial_info.state is Value("VendorState"),
  )
  let empty = parse_resource(uri, {
    "ReplicaInfo": { "ReplicaRole": "", "ReplicaState": null },
  }).volume()
  guard empty.replica_info() is Value(empty_info) else {
    fail("expected the explicit empty role")
  }
  assert_true(empty_info.role is Value("") && empty_info.state is Null)
}

///|
test "snapshot state and replica progress never supply a maintenance flag" {
  let uri = "/redfish/v1/Storage/array/Disks/snapshot"
  let snapshot = parse_resource(uri, {
    "ReplicaInfo": {
      "ReplicaType": "Snapshot",
      "ReplicaState": "Synchronized",
      "PercentSynced": 100,
    },
  }).volume()
  guard snapshot.replica_info() is Value(info) else {
    fail("expected the saved snapshot")
  }
  assert_true(
    info.state is Value("Synchronized") && info.percent_synced is Value(100L),
  )
  assert_true(info.sync_maintained is Missing)
  let zero = parse_resource(uri, {
    "ReplicaInfo": { "PercentSynced": 0, "SyncMaintained": false },
  }).volume()
  guard zero.replica_info() is Value(initial) else {
    fail("expected the explicit zero and false")
  }
  assert_true(
    initial.percent_synced is Value(0L) &&
    initial.sync_maintained is Value(false),
  )
  let unset = parse_resource(uri, {
    "ReplicaInfo": { "PercentSynced": null, "SyncMaintained": null },
  }).volume()
  guard unset.replica_info() is Value(unknown) else {
    fail("expected both null fields")
  }
  assert_true(unknown.percent_synced is Null && unknown.sync_maintained is Null)
  let mirror = parse_resource(uri, {
    "ReplicaInfo": { "ReplicaType": "Mirror", "SyncMaintained": true },
  }).volume()
  guard mirror.replica_info() is Value(maintained) else {
    fail("expected the declared maintenance flag")
  }
  assert_true(
    maintained.percent_synced is Missing &&
    maintained.sync_maintained is Value(true),
  )
}

///|
test "replica type and requested state retain the text and presence of their own fields" {
  let uri = "/redfish/v1/Storage/array/Disks/copy"
  let snapshot = parse_resource(uri, {
    "ReplicaInfo": {
      "ReplicaType": "Snapshot",
      "ReplicaState": "Synchronized",
      "RequestedReplicaState": null,
    },
  }).volume()
  guard snapshot.replica_info() is Value(done) else {
    fail("expected saved snapshot info")
  }
  assert_true(
    done.replica_type is Value("Snapshot") &&
    done.state is Value("Synchronized") &&
    done.requested_state is Null,
  )
  let requested = parse_resource(uri, {
    "ReplicaInfo": { "RequestedReplicaState": "VendorPending" },
  }).volume()
  guard requested.replica_info() is Value(pending) else {
    fail("expected the reported request")
  }
  assert_true(
    pending.requested_state is Value("VendorPending") &&
    pending.state is Missing &&
    pending.replica_type is Missing,
  )
  let typed = parse_resource(uri, {
    "ReplicaInfo": { "ReplicaType": "VendorCopy" },
  }).volume()
  guard typed.replica_info() is Value(kind) else {
    fail("expected reported replica type")
  }
  assert_true(
    kind.replica_type is Value("VendorCopy") &&
    kind.requested_state is Missing &&
    kind.state is Missing,
  )
  let empty = parse_resource(uri, {
    "ReplicaInfo": { "ReplicaType": null, "RequestedReplicaState": "" },
  }).volume()
  guard empty.replica_info() is Value(fields) else {
    fail("expected explicit null and empty fields")
  }
  assert_true(
    fields.replica_type is Null && fields.requested_state is Value(""),
  )
}
