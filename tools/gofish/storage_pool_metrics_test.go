package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSwordfishPoolReportedMetrics(t *testing.T) {
	const pool = "/redfish/v1/StorageServices/catalog/B/Pools/B"
	const metric = pool + "/Telemetry/live"
	correctable, saved := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		correctable, saved = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		pool: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q},"AllocatedVolumes":{"@odata.id":%q},
			"IOStatistics":{"ReadIORequests":999}
		}`, metric, pool+"/Allocated")),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"pool-live","CorrectableIOReadErrorCount":%d,
			"CorrectableIOWriteErrorCount":0,"UncorrectableIOReadErrorCount":null,
			"CompressionSavingsBytes":%d,"DeduplicationSavingsBytes":64,
			"ThinProvisioningSavingsBytes":0,"IOStatistics":{"ReadIOKiBytes":1024}
		}`, metric, correctable, saved)),
	}}
	owner, err := schemas.GetStoragePool(f, pool)
	if err != nil || owner == nil || !slices.Equal(f.calls, []string{pool}) {
		t.Fatalf("unexpected pool read or implicit metrics: %+v %v %v", owner, err, f.calls)
	}
	result, err := owner.Metrics()
	if err != nil || result == nil || result.ODataID != metric {
		t.Fatalf("unexpected declared pool metrics: %+v %v", result, err)
	}
	if result.CorrectableIOReadErrorCount == nil || int64(*result.CorrectableIOReadErrorCount) != correctable ||
		result.CorrectableIOWriteErrorCount == nil || *result.CorrectableIOWriteErrorCount != 0 ||
		result.UncorrectableIOReadErrorCount != nil || result.UncorrectableIOWriteErrorCount != nil ||
		result.CompressionSavingsBytes == nil || int64(*result.CompressionSavingsBytes) != saved ||
		result.DeduplicationSavingsBytes == nil || *result.DeduplicationSavingsBytes != 64 ||
		result.ThinProvisioningSavingsBytes == nil || *result.ThinProvisioningSavingsBytes != 0 {
		t.Fatalf("unexpected independently reported counters or savings: %+v", result)
	}
	if !slices.Equal(f.calls, []string{pool, metric}) {
		t.Fatalf("unexpected additional reads: %v", f.calls)
	}
}

func TestSwordfishPoolInlineReportedMetrics(t *testing.T) {
	const pool = "/redfish/v1/StorageServices/catalog/B/Pools/B"
	const metric = pool + "/Telemetry/live"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		pool: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q,"Id":"cache","DeduplicationSavingsBytes":0}
		}`, metric)),
		metric: driveVolumeReply(http.StatusOK, `{"DeduplicationSavingsBytes":100}`),
	}}
	owner, err := schemas.GetStoragePool(f, pool)
	if err != nil {
		t.Fatal(err)
	}
	initial, err := owner.Metrics()
	if err != nil || initial == nil || initial.DeduplicationSavingsBytes == nil ||
		*initial.DeduplicationSavingsBytes != 0 || !slices.Equal(f.calls, []string{pool}) {
		t.Fatalf("unexpected inline metrics: %+v %v %v", initial, err, f.calls)
	}
	current, err := owner.Metrics()
	if err != nil || current == nil || current.DeduplicationSavingsBytes == nil ||
		*current.DeduplicationSavingsBytes != 100 || !slices.Equal(f.calls, []string{pool, metric}) {
		t.Fatalf("unexpected linked metrics: %+v %v %v", current, err, f.calls)
	}
}
