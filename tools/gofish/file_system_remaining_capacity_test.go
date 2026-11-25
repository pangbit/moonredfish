package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFileSystemReportedRemainingCapacityIsIndependent(t *testing.T) {
	const a = "/redfish/v1/StorageServices/catalog/B/FileSystems/0"
	const b = "/redfish/v1/StorageServices/catalog/B/FileSystems/1"
	bytes := int64(9007199254740993)
	if strconv.IntSize < 64 {
		bytes = 512
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		a: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Capacity":{"Data":{"AllocatedBytes":%d,"ConsumedBytes":%d}},
			"RemainingCapacity":{"Data":{"AllocatedBytes":%d,"ConsumedBytes":null}},
			"RemainingCapacityPercent":50,"Metrics":{"@odata.id":"/redfish/v1/unused-metrics"}
		}`, bytes*2, bytes, bytes)),
		b: driveVolumeReply(http.StatusOK, `{
			"Capacity":{"Data":{"AllocatedBytes":1024,"ConsumedBytes":1024}},
			"RemainingCapacity":{"Data":{"AllocatedBytes":0}},"RemainingCapacityPercent":0
		}`),
	}}
	first, err := schemas.GetFileSystem(f, a)
	if err != nil {
		t.Fatal(err)
	}
	capacity, remaining := first.Capacity.Data, first.RemainingCapacity.Data
	if capacity.AllocatedBytes == nil || int64(*capacity.AllocatedBytes) != bytes*2 ||
		capacity.ConsumedBytes == nil || int64(*capacity.ConsumedBytes) != bytes ||
		remaining.AllocatedBytes == nil || int64(*remaining.AllocatedBytes) != bytes || remaining.ConsumedBytes != nil ||
		first.RemainingCapacityPercent == nil || *first.RemainingCapacityPercent != 50 {
		t.Fatalf("unexpected separate capacity or remaining observations: %+v %+v", capacity, remaining)
	}
	second, err := schemas.GetFileSystem(f, b)
	if err != nil || second == nil || second.RemainingCapacityPercent == nil || *second.RemainingCapacityPercent != 0 ||
		second.RemainingCapacity.Data.AllocatedBytes == nil || *second.RemainingCapacity.Data.AllocatedBytes != 0 ||
		!slices.Equal(f.calls, []string{a, b}) {
		t.Fatalf("unexpected observed zero or extra request: %+v %v %v", second, err, f.calls)
	}
}

func TestFileSystemMissingOrNullRemainingCapacityIsUncomputed(t *testing.T) {
	const a = "/redfish/v1/StorageServices/catalog/B/FileSystems/0"
	const b = "/redfish/v1/StorageServices/catalog/B/FileSystems/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		a: driveVolumeReply(http.StatusOK, `{"Capacity":{"Data":{"AllocatedBytes":8,"ConsumedBytes":1}}}`),
		b: driveVolumeReply(http.StatusOK, `{"Capacity":{"Data":{"AllocatedBytes":8,"ConsumedBytes":1}},
			"RemainingCapacity":{"Data":null},"RemainingCapacityPercent":null}`),
	}}
	for _, uri := range []string{a, b} {
		value, err := schemas.GetFileSystem(f, uri)
		if err != nil || value == nil || value.RemainingCapacityPercent != nil || value.RemainingCapacity.Data.AllocatedBytes != nil ||
			value.Capacity.Data.AllocatedBytes == nil || *value.Capacity.Data.AllocatedBytes != 8 {
			t.Fatalf("unexpected derived remaining capacity: %+v %v", value, err)
		}
	}
	if !slices.Equal(f.calls, []string{a, b}) {
		t.Fatalf("unexpected metrics or other resource GET: %v", f.calls)
	}
}
