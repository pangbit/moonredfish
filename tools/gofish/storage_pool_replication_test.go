package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStoragePoolReportsReplicationAndReplacementCount(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Pools/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"ReplicationEnabled":true,"RecoverableCapacitySourceCount":0,
			"CapacitySources@odata.count":1,"CapacitySources":[{"ProvidedCapacity":{"Data":{"AllocatedBytes":4096}}}],
			"AllocatedVolumes":{"@odata.id":"`+uri+`/unrequested-volume-catalog"},
			"Links":{"DedicatedSpareDrives":[{"@odata.id":"`+uri+`/unrequested-spare"}]}}`),
	}}
	pool, err := schemas.GetStoragePool(f, uri)
	if err != nil || pool == nil || !pool.ReplicationEnabled || pool.CapacitySourcesCount != 1 ||
		pool.RecoverableCapacitySourceCount == nil || *pool.RecoverableCapacitySourceCount != 0 ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected report or side request: %+v %v %v", pool, err, f.calls)
	}
}

func TestStoragePoolDoesNotDeriveReplacementReadiness(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Pools/0"
	const explicit = "/redfish/v1/StorageServices/site/Pools/1"
	const disabled = "/redfish/v1/StorageServices/site/Pools/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing:  driveVolumeReply(http.StatusOK, `{"CapacitySources@odata.count":5}`),
		explicit: driveVolumeReply(http.StatusOK, `{"ReplicationEnabled":null,"RecoverableCapacitySourceCount":null,"CapacitySources@odata.count":5}`),
		disabled: driveVolumeReply(http.StatusOK, `{"ReplicationEnabled":false,"RecoverableCapacitySourceCount":2}`),
	}}
	for _, uri := range []string{missing, explicit} {
		pool, err := schemas.GetStoragePool(f, uri)
		if err != nil || pool == nil || pool.ReplicationEnabled || pool.RecoverableCapacitySourceCount != nil ||
			pool.CapacitySourcesCount != 5 {
			t.Fatalf("unexpected inferred value: %+v %v", pool, err)
		}
	}
	pool, err := schemas.GetStoragePool(f, disabled)
	if err != nil || pool == nil || pool.ReplicationEnabled || pool.RecoverableCapacitySourceCount == nil ||
		*pool.RecoverableCapacitySourceCount != 2 || !slices.Equal(f.calls, []string{missing, explicit, disabled}) {
		t.Fatalf("unexpected independent flags/count or extra request: %+v %v %v", pool, err, f.calls)
	}
}
