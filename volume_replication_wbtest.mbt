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
