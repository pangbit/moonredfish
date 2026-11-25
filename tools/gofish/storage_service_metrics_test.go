package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSwordfishStorageServiceReportedMetrics(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const metric = service + "/Telemetry/current"
	saved, kib := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		saved, kib = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		service: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q},"StoragePools":{"@odata.id":%q},
			"Volumes":{"@odata.id":%q},"StorageSubsystems":[{"@odata.id":"/redfish/v1/Systems/node/Storage/array"}]
		}`, metric, service+"/Pools", service+"/Exports")),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"CompressionSavingsBytes":0,"DeduplicationSavingsBytes":%d,"ThinProvisioningSavingsBytes":null,
			"IOStatistics":{"ReadIOKiBytes":%d,"WriteIORequests":16,"NonIORequests":null,"WriteIORequestTime":"PT3.25S"}
		}`, metric, saved, kib)),
	}}
	owner, err := schemas.GetStorageService(f, service)
	if err != nil || owner == nil || !slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected service metadata or implicit metrics request: %+v %v %v", owner, err, f.calls)
	}
	result, err := owner.Metrics()
	if err != nil || result == nil || result.ODataID != metric {
		t.Fatalf("unexpected declared service metrics: %+v %v", result, err)
	}
	if result.CompressionSavingsBytes == nil || *result.CompressionSavingsBytes != 0 ||
		result.DeduplicationSavingsBytes == nil || int64(*result.DeduplicationSavingsBytes) != saved ||
		result.ThinProvisioningSavingsBytes != nil {
		t.Fatalf("unexpected separate service savings: %+v", result)
	}
	stats := result.IOStatistics
	if stats.ReadIOKiBytes == nil || int64(*stats.ReadIOKiBytes) != kib ||
		stats.WriteIORequests == nil || *stats.WriteIORequests != 16 ||
		stats.NonIORequests != nil || stats.ReadIORequests != nil ||
		stats.WriteIORequestTime != "PT3.25S" || !slices.Equal(f.calls, []string{service, metric}) {
		t.Fatalf("unexpected reported totals, text or extra GET: %+v %v", stats, f.calls)
	}
}

func TestSwordfishStorageServiceInlineMetrics(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const metric = service + "/Telemetry/current"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		service: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q,"Id":"saved","CompressionSavingsBytes":0}
		}`, metric)),
		metric: driveVolumeReply(http.StatusOK, `{"CompressionSavingsBytes":512}`),
	}}
	owner, err := schemas.GetStorageService(f, service)
	if err != nil {
		t.Fatal(err)
	}
	first, err := owner.Metrics()
	if err != nil || first == nil || first.CompressionSavingsBytes == nil ||
		*first.CompressionSavingsBytes != 0 || !slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected inline service reading: %+v %v %v", first, err, f.calls)
	}
	next, err := owner.Metrics()
	if err != nil || next == nil || next.CompressionSavingsBytes == nil ||
		*next.CompressionSavingsBytes != 512 || !slices.Equal(f.calls, []string{service, metric}) {
		t.Fatalf("unexpected next linked reading: %+v %v %v", next, err, f.calls)
	}
}
