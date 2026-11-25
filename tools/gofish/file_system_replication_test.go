package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFileSystemReportsReplicaTargetsWithoutReading(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/FileSystems/B"
	const local = "/redfish/v1/StorageServices/site/FileSystems/archive"
	const remote = "https://replica.example.invalid/redfish/v1/StorageServices/target/FileSystems/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{
			"ReplicationEnabled":false,"ReplicaTargets@odata.count":3,
			"ReplicaTargets":[{"@odata.id":"`+local+`"},{"@odata.id":"`+remote+`"}]}`),
	}}
	fs, err := schemas.GetFileSystem(f, uri)
	if err != nil || fs == nil || fs.ReplicationEnabled || fs.ReplicaTargetsCount != 3 ||
		len(fs.ReplicaTargets) != 2 || fs.ReplicaTargets[0].ODataID != local || fs.ReplicaTargets[1].ODataID != remote ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected replication metadata or replica request: %+v %v %v", fs, err, f.calls)
	}
}

func TestFileSystemDoesNotDeriveReplicationMetadata(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/FileSystems/0"
	const unset = "/redfish/v1/StorageServices/site/FileSystems/1"
	const empty = "/redfish/v1/StorageServices/site/FileSystems/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"Links":{"ReplicaCollection":[{"@odata.id":"/redfish/v1/unused-legacy"}]}}`),
		unset:   driveVolumeReply(http.StatusOK, `{"ReplicationEnabled":null,"ReplicaTargets@odata.count":null,"ReplicaTargets":null}`),
		empty:   driveVolumeReply(http.StatusOK, `{"ReplicationEnabled":false,"ReplicaTargets@odata.count":0,"ReplicaTargets":[]}`),
	}}
	for _, uri := range []string{missing, unset} {
		fs, err := schemas.GetFileSystem(f, uri)
		if err != nil || fs == nil || fs.ReplicationEnabled || fs.ReplicaTargetsCount != 0 || fs.ReplicaTargets != nil {
			t.Fatalf("unexpected inferred replica metadata: %+v %v", fs, err)
		}
	}
	fs, err := schemas.GetFileSystem(f, empty)
	if err != nil || fs == nil || fs.ReplicationEnabled || fs.ReplicaTargetsCount != 0 ||
		fs.ReplicaTargets == nil || len(fs.ReplicaTargets) != 0 || !slices.Equal(f.calls, []string{missing, unset, empty}) {
		t.Fatalf("unexpected empty replica targets or extra request: %+v %v %v", fs, err, f.calls)
	}
}
