///|
async test "file-system replica target text preserves order without reading local or remote targets" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/B"
  let local_uri = "/redfish/v1/StorageServices/site/FileSystems/archive"
  let remote = "https://replica.example.invalid/redfish/v1/StorageServices/target/FileSystems/B"
  let archive = Client::from_inventory(
    Map([
      (
        uri,
        {
          "ReplicationEnabled": false,
          "ReplicaTargets@odata.count": 3,
          "ReplicaTargets": [
            { "@odata.id": Json::string(local_uri) },
            { "@odata.id": Json::string(remote) },
          ],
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
  let fs = client.get_file_system(uri)
  assert_eq(fs.replication_enabled().value(), Some(false))
  assert_eq(fs.replica_targets_count().value(), Some(3L))
  assert_eq(fs.replica_target_uris().value(), Some([local_uri, remote]))
  assert_eq(seen, [uri])
}

///|
test "absence null or zero replication metadata is not substituted by legacy replica links" {
  let uri = "/redfish/v1/StorageServices/site/FileSystems/B"
  let missing = parse_resource(uri, {
    "Links": { "ReplicaCollection": [{ "@odata.id": uri + "/unused-legacy" }] },
  }).file_system()
  let unset = parse_resource(uri, {
    "ReplicationEnabled": null,
    "ReplicaTargets@odata.count": null,
    "ReplicaTargets": null,
  }).file_system()
  let empty = parse_resource(uri, {
    "ReplicationEnabled": false,
    "ReplicaTargets@odata.count": 0,
    "ReplicaTargets": [],
  }).file_system()
  assert_true(missing.replication_enabled() is Missing)
  assert_true(missing.replica_targets_count() is Missing)
  assert_true(missing.replica_target_uris() is Missing)
  assert_true(unset.replication_enabled() is Null)
  assert_true(unset.replica_targets_count() is Null)
  assert_true(unset.replica_target_uris() is Null)
  assert_eq(empty.replication_enabled().value(), Some(false))
  assert_eq(empty.replica_targets_count().value(), Some(0L))
  assert_eq(empty.replica_target_uris().value(), Some([]))
}

///|
test "file system replica info reads independent inline observations" {
  let uri = "/redfish/v1/StorageServices/demo/FileSystems/A"
  let fs = parse_resource(uri, {
    "ReplicaInfo": {
      "ReplicaRole": "Target",
      "ReplicaState": "Unsynchronized",
      "PercentSynced": 0,
      "SyncMaintained": false,
      "Replica": { "@odata.id": "/redfish/v1/StorageServices/demo/FileSystems/source" },
    },
  }).file_system()
  guard fs.replica_info() is Value(info) else { fail("expected reported replica info") }
  assert_true(info.role is Value("Target") && info.state is Value("Unsynchronized"))
  assert_true(info.percent_synced is Value(0L) && info.sync_maintained is Value(false))
  let partial = parse_resource(uri, {
    "ReplicaInfo": {
      "ReplicaRole": null, "RequestedReplicaState": "Synchronized",
      "PercentSynced": 75, "SyncMaintained": null,
    },
  }).file_system()
  guard partial.replica_info() is Value(saved) else { fail("expected partial replica info") }
  assert_true(saved.role is Null && saved.state is Missing)
  assert_true(saved.percent_synced is Value(75L) && saved.sync_maintained is Null)
}

///|
test "file system distinguishes absent, null and empty replica info" {
  let uri = "/redfish/v1/StorageServices/demo/FileSystems/A"
  let other = parse_resource(uri, {
    "ReplicationEnabled": true,
    "ReplicaTargets": [{ "@odata.id": "/redfish/v1/StorageServices/demo/FileSystems/B" }],
  }).file_system()
  assert_true(other.replica_info() is Missing)
  assert_true(parse_resource(uri, { "ReplicaInfo": null }).file_system().replica_info() is Null)
  let empty = parse_resource(uri, { "ReplicaInfo": {} }).file_system()
  guard empty.replica_info() is Value(info) else { fail("expected an empty replica object") }
  assert_true(info.role is Missing && info.state is Missing)
  assert_true(info.percent_synced is Missing && info.sync_maintained is Missing)
}
