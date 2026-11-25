package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageThresholdsAreReportedPerResource(t *testing.T) {
	const fs = "/redfish/v1/StorageServices/site/FileSystems/0"
	const pool = "/redfish/v1/StorageServices/site/Pools/0"
	const volume = "/redfish/v1/StorageServices/site/Volumes/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		fs:   driveVolumeReply(http.StatusOK, `{"LowSpaceWarningThresholdPercents":[15,null,5,15]}`),
		pool: driveVolumeReply(http.StatusOK, `{"LowSpaceWarningThresholdPercents":[20,10]}`),
		volume: driveVolumeReply(http.StatusOK, `{"LowSpaceWarningThresholdPercents":[10,5,0],"RemainingCapacityPercent":0,
			"Links":{"ProvidingStoragePool":{"@odata.id":"`+pool+`"}}}`),
	}}
	a, err := schemas.GetFileSystem(f, fs)
	if err != nil || a == nil {
		t.Fatalf("unexpected file system: %+v %v", a, err)
	}
	b, err := schemas.GetStoragePool(f, pool)
	if err != nil || b == nil {
		t.Fatalf("unexpected storage pool: %+v %v", b, err)
	}
	c, err := schemas.GetVolume(f, volume)
	if err != nil || c == nil {
		t.Fatalf("unexpected volume: %+v %v", c, err)
	}
	v := func(number int) *int { return &number }
	same := func(x, y *int) bool {
		return x == nil && y == nil || x != nil && y != nil && *x == *y
	}
	if !slices.EqualFunc(a.LowSpaceWarningThresholdPercents, []*int{v(15), nil, v(5), v(15)}, same) ||
		!slices.EqualFunc(b.LowSpaceWarningThresholdPercents, []*int{v(20), v(10)}, same) ||
		!slices.EqualFunc(c.LowSpaceWarningThresholdPercents, []*int{v(10), v(5), v(0)}, same) ||
		!slices.Equal(f.calls, []string{fs, pool, volume}) {
		t.Fatalf("unexpected thresholds or side request: %+v %+v %+v %v", a, b, c, f.calls)
	}
}

func TestStorageThresholdArrayPresence(t *testing.T) {
	const fs = "/redfish/v1/StorageServices/site/FileSystems/0"
	const pool = "/redfish/v1/StorageServices/site/Pools/0"
	const volume = "/redfish/v1/StorageServices/site/Volumes/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		fs:     driveVolumeReply(http.StatusOK, `{"RemainingCapacityPercent":4}`),
		pool:   driveVolumeReply(http.StatusOK, `{"LowSpaceWarningThresholdPercents":null,"RemainingCapacityPercent":4}`),
		volume: driveVolumeReply(http.StatusOK, `{"LowSpaceWarningThresholdPercents":[],"RemainingCapacityPercent":4}`),
	}}
	a, err := schemas.GetFileSystem(f, fs)
	if err != nil || a == nil || a.LowSpaceWarningThresholdPercents != nil {
		t.Fatalf("unexpected missing thresholds: %+v %v", a, err)
	}
	b, err := schemas.GetStoragePool(f, pool)
	if err != nil || b == nil || b.LowSpaceWarningThresholdPercents != nil {
		t.Fatalf("unexpected null thresholds: %+v %v", b, err)
	}
	c, err := schemas.GetVolume(f, volume)
	if err != nil || c == nil || c.LowSpaceWarningThresholdPercents == nil || len(c.LowSpaceWarningThresholdPercents) != 0 ||
		!slices.Equal(f.calls, []string{fs, pool, volume}) {
		t.Fatalf("unexpected explicitly empty thresholds or side requests: %+v %v %v", c, err, f.calls)
	}
}
