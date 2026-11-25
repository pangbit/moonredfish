package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsCapacityBreakdownAndPercent(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"CapacityBytes":2048,"Capacity":{
			"Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":0},
			"Metadata":null,"Snapshot":{"AllocatedBytes":0},"IsThinProvisioned":false},
			"RemainingCapacityPercent":70,"Metrics":{"@odata.id":"/redfish/v1/unrequested-metrics"}}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || volume.CapacityBytes == nil || *volume.CapacityBytes != 2048 ||
		volume.RemainingCapacityPercent == nil || *volume.RemainingCapacityPercent != 70 {
		t.Fatalf("unexpected reported size or percent: %+v %v", volume, err)
	}
	capacity := volume.Capacity
	if capacity.Data.AllocatedBytes == nil || int64(*capacity.Data.AllocatedBytes) != 9007199254740993 ||
		capacity.Data.ConsumedBytes == nil || *capacity.Data.ConsumedBytes != 0 || capacity.Metadata.AllocatedBytes != nil ||
		capacity.Snapshot.AllocatedBytes == nil || *capacity.Snapshot.AllocatedBytes != 0 ||
		capacity.Snapshot.ConsumedBytes != nil || capacity.IsThinProvisioned || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected categories or extra request: %+v %v", capacity, f.calls)
	}
}

func TestVolumeDoesNotDeriveRemainingCapacity(t *testing.T) {
	const known = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const zero = "/redfish/v1/StorageServices/site/Volumes/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		known: driveVolumeReply(http.StatusOK, `{"Capacity":{"Data":{"AllocatedBytes":1024,"ConsumedBytes":1024}}}`),
		unset: driveVolumeReply(http.StatusOK, `{"CapacityBytes":8192,"Capacity":null,"RemainingCapacityPercent":null}`),
		zero:  driveVolumeReply(http.StatusOK, `{"RemainingCapacityPercent":0}`),
	}}
	for _, uri := range []string{known, unset} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil || volume.RemainingCapacityPercent != nil {
			t.Fatalf("unexpected derived percentage: %+v %v", volume, err)
		}
	}
	volume, err := schemas.GetVolume(f, zero)
	if err != nil || volume == nil || volume.Capacity.Data.AllocatedBytes != nil ||
		volume.RemainingCapacityPercent == nil || *volume.RemainingCapacityPercent != 0 ||
		!slices.Equal(f.calls, []string{known, unset, zero}) {
		t.Fatalf("unexpected explicit zero or read: %+v %v %v", volume, err, f.calls)
	}
}
