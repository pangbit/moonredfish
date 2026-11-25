package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestComputeStorageReportedMetrics(t *testing.T) {
	const storage = "/redfish/v1/Systems/node/Storage/array"
	const metric = storage + "/Telemetry/current"
	saved, requests := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		saved, requests = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		storage: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q},"Volumes":{"@odata.id":%q},"StoragePools":{"@odata.id":%q}
		}`, metric, storage+"/Volumes", storage+"/Pools")),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"CompressionSavingsBytes":%d,"DeduplicationSavingsBytes":0,
			"ThinProvisioningSavingsBytes":null,"IOStatistics":{"ReadIORequests":%d,
			"ReadIOKiBytes":128,"WriteIORequests":0,"ReadIORequestTime":"PT2S"}
		}`, metric, saved, requests)),
	}}
	owner, err := schemas.GetStorage(f, storage)
	if err != nil || owner == nil || !slices.Equal(f.calls, []string{storage}) {
		t.Fatalf("unexpected storage or implicit metrics request: %+v %v %v", owner, err, f.calls)
	}
	result, err := owner.Metrics()
	if err != nil || result == nil || result.ODataID != metric {
		t.Fatalf("unexpected storage metrics: %+v %v", result, err)
	}
	if result.CompressionSavingsBytes == nil || int64(*result.CompressionSavingsBytes) != saved ||
		result.DeduplicationSavingsBytes == nil || *result.DeduplicationSavingsBytes != 0 ||
		result.ThinProvisioningSavingsBytes != nil {
		t.Fatalf("unexpected separate current savings: %+v", result)
	}
	io := result.IOStatistics
	if io.ReadIORequests == nil || int64(*io.ReadIORequests) != requests || io.ReadIOKiBytes == nil ||
		*io.ReadIOKiBytes != 128 || io.WriteIORequests == nil || *io.WriteIORequests != 0 ||
		io.ReadIORequestTime != "PT2S" || io.WriteIOKiBytes != nil ||
		!slices.Equal(f.calls, []string{storage, metric}) {
		t.Fatalf("unexpected subsystem totals, duration or extra request: %+v %v", io, f.calls)
	}
}

func TestComputeStorageInlineMetrics(t *testing.T) {
	const storage = "/redfish/v1/Systems/node/Storage/array"
	const metric = storage + "/Telemetry/current"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		storage: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q,"Id":"archive","DeduplicationSavingsBytes":0}
		}`, metric)),
		metric: driveVolumeReply(http.StatusOK, `{"DeduplicationSavingsBytes":100}`),
	}}
	owner, err := schemas.GetStorage(f, storage)
	if err != nil {
		t.Fatal(err)
	}
	first, err := owner.Metrics()
	if err != nil || first == nil || first.DeduplicationSavingsBytes == nil ||
		*first.DeduplicationSavingsBytes != 0 || !slices.Equal(f.calls, []string{storage}) {
		t.Fatalf("unexpected expanded metrics: %+v %v %v", first, err, f.calls)
	}
	next, err := owner.Metrics()
	if err != nil || next == nil || next.DeduplicationSavingsBytes == nil ||
		*next.DeduplicationSavingsBytes != 100 || !slices.Equal(f.calls, []string{storage, metric}) {
		t.Fatalf("unexpected next linked metrics: %+v %v %v", next, err, f.calls)
	}
}
