package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeSeparatesReplicaTargetDeclarations(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/B"
	const onService = uri + "/archive"
	const offService = "https://replica.example.invalid/redfish/v1/StorageServices/remote/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"ReplicationEnabled":false,"ReplicaTargets@odata.count":2,
			"ReplicaTargets":[{"@odata.id":"`+onService+`"}],
			"RemoteReplicaTargets":["`+offService+`",null,"","`+offService+`"]}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || volume.ReplicationEnabled || volume.ReplicaTargetsCount != 2 ||
		len(volume.ReplicaTargets) != 1 || volume.ReplicaTargets[0].ODataID != onService ||
		!slices.Equal(volume.RemoteReplicaTargets, []string{offService, "", "", offService}) ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected replica metadata or target GET: %+v %v %v", volume, err, f.calls)
	}
}

func TestVolumeReplicationFieldsRemainIndependent(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const empty = "/redfish/v1/StorageServices/site/Volumes/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"RemoteReplicaTargets":["https://replica.example.invalid/replica"]}`),
		unset: driveVolumeReply(http.StatusOK, `{"ReplicationEnabled":null,"ReplicaTargets@odata.count":null,
			"ReplicaTargets":null,"RemoteReplicaTargets":null}`),
		empty: driveVolumeReply(http.StatusOK, `{"ReplicationEnabled":false,"ReplicaTargets@odata.count":0,
			"ReplicaTargets":[],"RemoteReplicaTargets":[]}`),
	}}
	a, err := schemas.GetVolume(f, missing)
	if err != nil || a == nil || a.ReplicationEnabled || a.ReplicaTargetsCount != 0 || a.ReplicaTargets != nil ||
		!slices.Equal(a.RemoteReplicaTargets, []string{"https://replica.example.invalid/replica"}) {
		t.Fatalf("unexpected inferred replica data: %+v %v", a, err)
	}
	b, err := schemas.GetVolume(f, unset)
	if err != nil || b == nil || b.ReplicationEnabled || b.ReplicaTargetsCount != 0 || b.ReplicaTargets != nil ||
		b.RemoteReplicaTargets != nil {
		t.Fatalf("unexpected null metadata: %+v %v", b, err)
	}
	c, err := schemas.GetVolume(f, empty)
	if err != nil || c == nil || c.ReplicationEnabled || c.ReplicaTargetsCount != 0 ||
		c.ReplicaTargets == nil || len(c.ReplicaTargets) != 0 ||
		c.RemoteReplicaTargets == nil || len(c.RemoteReplicaTargets) != 0 ||
		!slices.Equal(f.calls, []string{missing, unset, empty}) {
		t.Fatalf("unexpected empty metadata or target request: %+v %v %v", c, err, f.calls)
	}
}
