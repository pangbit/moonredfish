package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReadDeclaredProvidingPool(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/B"
	const provider = "/redfish/v1/StorageServices/site/Placement/other/Pool/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"Links":{"ProvidingStoragePool":{"@odata.id":"`+provider+`"}},
			"CapacitySources":[{"ProvidingPools":{"@odata.id":"/redfish/v1/unrequested-providers"}}]}`),
		provider: driveVolumeReply(http.StatusOK, `{"@odata.id":"`+provider+`","Capacity":{"Data":{"AllocatedBytes":9007199254740993}},
			"AllocatedVolumes":{"@odata.id":"/redfish/v1/unrequested-allocation"}}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected volume or implicit providing pool request: %+v %v %v", volume, err, f.calls)
	}
	pool, err := volume.ProvidingStoragePool()
	if err != nil || pool == nil || pool.ODataID != provider || pool.Capacity.Data.AllocatedBytes == nil ||
		int64(*pool.Capacity.Data.AllocatedBytes) != 9007199254740993 || !slices.Equal(f.calls, []string{uri, provider}) {
		t.Fatalf("unexpected pool capacity or extra request: %+v %v %v", pool, err, f.calls)
	}
}

func TestVolumeProvidingPoolDoesNotFallBack(t *testing.T) {
	const absent = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const declared = "/redfish/v1/StorageServices/site/Volumes/2"
	const unavailable = "/redfish/v1/StorageServices/site/Placement/other/Pool/unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		absent: driveVolumeReply(http.StatusOK, `{"ProvidingStoragePool":{"@odata.id":"/redfish/v1/unrequested-root-decoy"},
			"CapacitySources":[{"ProvidingPools":{"@odata.id":"/redfish/v1/unrequested-providers"}}]}`),
		unset:       driveVolumeReply(http.StatusOK, `{"Links":{"ProvidingStoragePool":null}}`),
		declared:    driveVolumeReply(http.StatusOK, `{"Links":{"ProvidingStoragePool":{"@odata.id":"`+unavailable+`"}}}`),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic pool unavailable"}}`),
	}}
	for _, uri := range []string{absent, unset} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil {
			t.Fatalf("unexpected volume: %+v %v", volume, err)
		}
		pool, err := volume.ProvidingStoragePool()
		if err != nil || pool != nil {
			t.Fatalf("unexpected inferred pool: %+v %v", pool, err)
		}
	}
	volume, err := schemas.GetVolume(f, declared)
	if err != nil || volume == nil {
		t.Fatalf("unexpected volume: %+v %v", volume, err)
	}
	_, err = volume.ProvidingStoragePool()
	if status(err) != http.StatusNotFound || !slices.Equal(f.calls, []string{absent, unset, declared, unavailable}) {
		t.Fatalf("unexpected discarded 404 or additional request: %v %v", err, f.calls)
	}
}
