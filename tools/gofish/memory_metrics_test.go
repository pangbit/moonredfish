package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestMemoryModuleMetricsInventory(t *testing.T) {
	const dimm = "/redfish/v1/Systems/node/Memory/dimm0"
	const metrics = dimm + "/Telemetry/summary"
	const payload = `{"Id":"summary","BandwidthPercent":36.5,"BlockSizeBytes":4096,"CapacityUtilizationPercent":25.5,
	  "CorrectedPersistentErrorCount":0,"CorrectedVolatileErrorCount":9007199254740993,
	  "DirtyShutdownCount":null,"OperatingSpeedMHz":4800,
	  "CurrentPeriod":{"BlocksRead":17,"BlocksWritten":0,"CorrectableECCErrorCount":3,
	  "UncorrectableECCErrorCount":0,"IndeterminateCorrectableErrorCount":null},
	  "LifeTime":{"BlocksRead":9223372036854775807,"BlocksWritten":800,"CorrectableECCErrorCount":21,
	  "UncorrectableECCErrorCount":1,"IndeterminateUncorrectableErrorCount":2},
	  "LifetimeStartDateTime":"2025-01-01T00:00:00Z",
	  "HealthData":{"DataLossDetected":false,"LastShutdownSuccess":true,"PerformanceDegraded":null,
	  "PredictedMediaLifeLeftPercent":87.5,"RemainingSpareBlockPercentage":94,"AlarmTrips":{"Temperature":false}}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		dimm:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"dimm0","Metrics":{"@odata.id":%q}}`, metrics)),
		metrics: driveVolumeReply(http.StatusOK, payload, payload),
	}}
	module, err := schemas.GetMemory(f, dimm)
	if err != nil {
		t.Fatal(err)
	}
	got, err := module.Metrics()
	if err != nil || got == nil {
		t.Fatalf("expected advertised module metrics: %v", err)
	}
	current, lifetime, health := got.CurrentPeriod, got.LifeTime, got.HealthData
	for _, tc := range []struct {
		name string
		got  *int
		want int64
	}{
		{"block size", got.BlockSizeBytes, 4096},
		{"reported speed", got.OperatingSpeedMHz, 4800},
		{"persistent errors", got.CorrectedPersistentErrorCount, 0},
		{"volatile errors", got.CorrectedVolatileErrorCount, 9007199254740993},
		{"current blocks read", current.BlocksRead, 17},
		{"current blocks written", current.BlocksWritten, 0},
		{"lifetime blocks read", lifetime.BlocksRead, 9223372036854775807},
		{"lifetime blocks written", lifetime.BlocksWritten, 800},
		{"current corrected ECC", current.CorrectableECCErrorCount, 3},
		{"current uncorrectable ECC", current.UncorrectableECCErrorCount, 0},
		{"lifetime corrected ECC", lifetime.CorrectableECCErrorCount, 21},
		{"lifetime uncorrectable ECC", lifetime.UncorrectableECCErrorCount, 1},
		{"lifetime indeterminate errors", lifetime.IndeterminateUncorrectableErrorCount, 2},
	} {
		if tc.got == nil || int64(*tc.got) != tc.want {
			t.Errorf("%s: expected exact reported value %d", tc.name, tc.want)
		}
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"bandwidth percent", got.BandwidthPercent, 36.5},
		{"utilization percent", got.CapacityUtilizationPercent, 25.5},
		{"media life percent", health.PredictedMediaLifeLeftPercent, 87.5},
		{"spare blocks percent", health.RemainingSpareBlockPercentage, 94},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected reported value %g", tc.name, tc.want)
		}
	}
	if got.DirtyShutdownCount != nil || current.IndeterminateCorrectableErrorCount != nil ||
		current.IndeterminateUncorrectableErrorCount != nil || health.DataLossDetected || !health.LastShutdownSuccess ||
		health.PerformanceDegraded || got.LifetimeStartDateTime != "2025-01-01T00:00:00Z" {
		t.Fatalf("unexpected optional observations: %+v", got)
	}
	direct, err := schemas.GetMemoryMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != got.ID {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{dimm, metrics, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
