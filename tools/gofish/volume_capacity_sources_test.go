package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsInlineCapacitySources(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"CapacityBytes":2048,"CapacitySources@odata.count":2,"CapacitySources":[
			{"ProvidedCapacity":{"Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":0}},
			 "ProvidingPools":{"@odata.id":"/redfish/v1/StorageServices/site/ignored-provider-pools"}}]}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || volume.CapacityBytes == nil || *volume.CapacityBytes != 2048 ||
		volume.CapacitySourcesCount != 2 || len(volume.CapacitySources) != 1 {
		t.Fatalf("unexpected volume capacity or source count: %+v %v", volume, err)
	}
	data := volume.CapacitySources[0].ProvidedCapacity.Data
	if data.AllocatedBytes == nil || int64(*data.AllocatedBytes) != 9007199254740993 ||
		data.ConsumedBytes == nil || *data.ConsumedBytes != 0 ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reported row or linked provider request: %+v %v", data, f.calls)
	}
}

func TestVolumeDoesNotInferCapacitySourcesCount(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const empty = "/redfish/v1/StorageServices/site/Volumes/2"
	const rows = "/redfish/v1/StorageServices/site/Volumes/3"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{}`),
		unset:   driveVolumeReply(http.StatusOK, `{"CapacitySources":null,"CapacitySources@odata.count":null}`),
		empty:   driveVolumeReply(http.StatusOK, `{"CapacitySources":[],"CapacitySources@odata.count":0}`),
		rows:    driveVolumeReply(http.StatusOK, `{"CapacitySources":[{"ProvidedCapacity":{}}]}`),
	}}
	for _, uri := range []string{missing, unset} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil || volume.CapacitySources != nil || volume.CapacitySourcesCount != 0 {
			t.Fatalf("unexpected rows or inferred count for %s: %+v %v", uri, volume, err)
		}
	}
	a, err := schemas.GetVolume(f, empty)
	if err != nil || a == nil || a.CapacitySources == nil || len(a.CapacitySources) != 0 || a.CapacitySourcesCount != 0 {
		t.Fatalf("unexpected explicit empty: %+v %v", a, err)
	}
	b, err := schemas.GetVolume(f, rows)
	if err != nil || b == nil || len(b.CapacitySources) != 1 || b.CapacitySourcesCount != 0 ||
		!slices.Equal(f.calls, []string{missing, unset, empty, rows}) {
		t.Fatalf("unexpected supplied rows or linked source requests: %+v %v %v", b, err, f.calls)
	}
}
