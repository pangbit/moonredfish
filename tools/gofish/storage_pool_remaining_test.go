package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStoragePoolUsesReportedRemainingPercent(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Pools/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{
			"Capacity":{"Data":{"AllocatedBytes":1024,"ConsumedBytes":1024}},
			"RemainingCapacityPercent":0,
			"Metrics":{"@odata.id":"/redfish/v1/StorageServices/site/Pools/0/unrequested-metrics"},
			"AllocatedVolumes":{"@odata.id":"/redfish/v1/StorageServices/site/Pools/0/unrequested-volumes"}
		}`),
	}}
	pool, err := schemas.GetStoragePool(f, uri)
	if err != nil || pool == nil || pool.RemainingCapacityPercent == nil ||
		*pool.RemainingCapacityPercent != 0 || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected remaining capacity or extra request: %+v %v %v", pool, err, f.calls)
	}
}

func TestStoragePoolDoesNotDeriveRemainingPercent(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Pools/0"
	const explicit = "/redfish/v1/StorageServices/site/Pools/1"
	const reported = "/redfish/v1/StorageServices/site/Pools/2"
	const capacity = `"Capacity":{"Data":{"AllocatedBytes":8,"ConsumedBytes":2}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing:  driveVolumeReply(http.StatusOK, `{`+capacity+`}`),
		explicit: driveVolumeReply(http.StatusOK, `{`+capacity+`,"RemainingCapacityPercent":null}`),
		reported: driveVolumeReply(http.StatusOK, `{`+capacity+`,"RemainingCapacityPercent":70}`),
	}}
	for _, uri := range []string{missing, explicit} {
		pool, err := schemas.GetStoragePool(f, uri)
		if err != nil || pool == nil || pool.RemainingCapacityPercent != nil {
			t.Fatalf("unexpected computed percentage for %s: %+v %v", uri, pool, err)
		}
	}
	pool, err := schemas.GetStoragePool(f, reported)
	if err != nil || pool == nil || pool.RemainingCapacityPercent == nil || *pool.RemainingCapacityPercent != 70 ||
		!slices.Equal(f.calls, []string{missing, explicit, reported}) {
		t.Fatalf("unexpected reported percentage or requests: %+v %v %v", pool, err, f.calls)
	}
}
