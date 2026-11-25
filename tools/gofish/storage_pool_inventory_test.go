package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSwordfishStoragePoolReportedCapacity(t *testing.T) {
	const owner = "/redfish/v1/StorageServices/catalog/B"
	const pools = owner + "/Pools"
	const next = pools + "?$skiptoken=second"
	const b, unavailable, a = pools + "/B", pools + "/unavailable", pools + "/A"
	allocated := int64(9007199254740993)
	if strconv.IntSize < 64 {
		allocated = 1073741824
	}
	consumed := allocated - 1
	aBody := `{"Id":"A","Capacity":null}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"StoragePools":{"@odata.id":%q},"Volumes":{"@odata.id":%q}}`, pools, owner+"/Exports")),
		pools: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, unavailable, next)),
		next:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","Status":{"Health":"Warning"},"Capacity":{
				"Data":{"AllocatedBytes":%d,"ConsumedBytes":%d,"GuaranteedBytes":0,"ProvisionedBytes":null},
				"Metadata":null,"Snapshot":{"AllocatedBytes":0},"IsThinProvisioned":false},
			"AllocatedVolumes":{"@odata.id":"/redfish/v1/StorageServices/ignored/volumes"},
			"CapacitySources":[{"ProvidingDrives":{"@odata.id":"/redfish/v1/StorageServices/ignored/media"}}],
			"Metrics":{"@odata.id":"/redfish/v1/StorageServices/ignored/metrics"}
		}`, allocated, consumed)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		a:           driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	service, err := schemas.GetStorageService(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := service.StoragePools()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" || items[0].Status.Health != "Warning" {
		t.Fatalf("unexpected storage pool order, status or unavailable URI: %+v %v", items, err)
	}
	cap := items[0].Capacity
	if cap.Data.AllocatedBytes == nil || int64(*cap.Data.AllocatedBytes) != allocated ||
		cap.Data.ConsumedBytes == nil || int64(*cap.Data.ConsumedBytes) != consumed ||
		cap.Data.GuaranteedBytes == nil || *cap.Data.GuaranteedBytes != 0 ||
		cap.Data.ProvisionedBytes != nil || cap.Metadata.ConsumedBytes != nil ||
		cap.Snapshot.AllocatedBytes == nil || *cap.Snapshot.AllocatedBytes != 0 ||
		cap.Snapshot.ConsumedBytes != nil || cap.IsThinProvisioned {
		t.Fatalf("unexpected reported capacity fields: %+v", cap)
	}
	direct, err := schemas.GetStoragePool(f, a)
	if err != nil || direct == nil || direct.ID != "A" || direct.Capacity.Data.AllocatedBytes != nil {
		t.Fatalf("unexpected direct pool result: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, pools, next, b, unavailable, a, a}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected pool backing, allocation, metric or provisioning read: %v", f.calls)
	}
}
