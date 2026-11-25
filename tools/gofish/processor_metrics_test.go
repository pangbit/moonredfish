package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestProcessorMetricsInventory(t *testing.T) {
	const processor = "/redfish/v1/Systems/node/Processors/cpu0"
	const metrics = processor + "/Telemetry/current"
	const sensor = "/redfish/v1/Chassis/rack/Sensors/cpu-core-voltage"
	payload := fmt.Sprintf(`{"Id":"current","OperatingSpeedMHz":2850,"AverageFrequencyMHz":2675.5,"BandwidthPercent":62.5,
	  "FrequencyRatio":1.2,"KernelPercent":15.5,"UserPercent":37.25,"ConsumedPowerWatt":125.25,
	  "TemperatureCelsius":58.5,"ThrottlingCelsius":6.5,"CoreVoltage":{"Reading":0.925,"DataSourceUri":%q},
	  "LocalMemoryBandwidthBytes":9007199254740993,"RemoteMemoryBandwidthBytes":null,
	  "CorrectableCoreErrorCount":9223372036854775807,"UncorrectableCoreErrorCount":0,
	  "CorrectableOtherErrorCount":2,"PowerLimitThrottleDuration":"PT2.5S","ThermalLimitThrottleDuration":"PT0S",
	  "LifetimeStartDateTime":"2025-01-01T00:00:00Z","CoreMetrics":[]}`, sensor)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		processor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ProcessorType":"CPU","MaxSpeedMHz":3300,"Metrics":{"@odata.id":%q}}`, metrics)),
		metrics:   driveVolumeReply(http.StatusOK, payload, payload),
	}}
	unit, err := schemas.GetProcessor(f, processor)
	if err != nil {
		t.Fatal(err)
	}
	got, err := unit.Metrics()
	if err != nil || got == nil {
		t.Fatalf("expected explicitly linked processor metrics: %v", err)
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"average frequency", got.AverageFrequencyMHz, 2675.5},
		{"bandwidth percent", got.BandwidthPercent, 62.5},
		{"frequency ratio", got.FrequencyRatio, 1.2},
		{"kernel time", got.KernelPercent, 15.5},
		{"user time", got.UserPercent, 37.25},
		{"power", got.ConsumedPowerWatt, 125.25},
		{"temperature", got.TemperatureCelsius, 58.5},
		{"throttle headroom", got.ThrottlingCelsius, 6.5},
		{"voltage", got.CoreVoltage.Reading, 0.925},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected reported value %g", tc.name, tc.want)
		}
	}
	for _, tc := range []struct {
		name string
		got  *int
		want int64
	}{
		{"operating speed", got.OperatingSpeedMHz, 2850},
		{"local bytes", got.LocalMemoryBandwidthBytes, 9007199254740993},
		{"correctable core errors", got.CorrectableCoreErrorCount, 9223372036854775807},
		{"uncorrectable core errors", got.UncorrectableCoreErrorCount, 0},
		{"correctable other errors", got.CorrectableOtherErrorCount, 2},
	} {
		if tc.got == nil || int64(*tc.got) != tc.want {
			t.Errorf("%s: expected exact reported value %d", tc.name, tc.want)
		}
	}
	if got.RemoteMemoryBandwidthBytes != nil || got.UncorrectableOtherErrorCount != nil ||
		got.CoreVoltage.DataSourceURI != sensor || got.PowerLimitThrottleDuration != "PT2.5S" ||
		got.ThermalLimitThrottleDuration != "PT0S" || got.LifetimeStartDateTime != "2025-01-01T00:00:00Z" {
		t.Fatalf("unexpected reported limits and optional fields: %+v", got)
	}
	direct, err := schemas.GetProcessorMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != got.ID {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{processor, metrics, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
