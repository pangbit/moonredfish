package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestThermalMetricsInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const subsystem = rack + "/ThermalSubsystem"
	const metrics = subsystem + "/Telemetry/summary"
	const intake = rack + "/Sensors/inlet"
	const internal = rack + "/Sensors/internal"
	payload := fmt.Sprintf(`{
	  "Id":"thermal",
	  "TemperatureSummaryCelsius":{"Intake":{"Reading":23.5,"DataSourceUri":%q},"Exhaust":{"Reading":null},"Ambient":null},
	  "TemperatureReadingsCelsius":[{"Reading":0,"DataSourceUri":%q,"DeviceName":"Board"},{"Reading":23.5,"DataSourceUri":%q},{}],
	  "TemperatureReadingsCelsius@odata.count":3,
	  "AirFlowCubicMetersPerMinute":{"Reading":7.5},
	  "DeltaPressurekPa":{"Reading":-0.125},
	  "PowerWatts":{"Reading":84.25},
	  "EnergykWh":{"Reading":1.25,"LifetimeReading":5.5},
	  "HeaterSummary":{"TotalPrePowerOnHeatingTimeSeconds":0,"TotalRuntimeHeatingTimeSeconds":2700000000}
	}`, intake, internal, intake)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalSubsystem":{"@odata.id":%q}}`, subsystem)),
		subsystem: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalMetrics":{"@odata.id":%q}}`, metrics)),
		metrics:   driveVolumeReply(http.StatusOK, payload, payload),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	thermal, err := chassis.ThermalSubsystem()
	if err != nil {
		t.Fatal(err)
	}
	result, err := thermal.ThermalMetrics()
	if err != nil || result == nil {
		t.Fatalf("expected linked thermal metrics: %v", err)
	}
	summary := result.TemperatureSummaryCelsius
	if summary.Intake.DataSourceURI != intake || summary.Exhaust.Reading != nil ||
		summary.Ambient.Reading != nil || summary.Internal.Reading != nil {
		t.Fatalf("unexpected temperature summary: %+v", summary)
	}
	reads := result.TemperatureReadingsCelsius
	if result.TemperatureReadingsCelsiusCount != 3 || len(reads) != 3 ||
		reads[0].DataSourceURI != internal || reads[0].DeviceName != "Board" ||
		reads[1].DataSourceURI != intake || reads[2].Reading != nil {
		t.Fatalf("unexpected array count, readings, or order: %+v", result)
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"intake", summary.Intake.Reading, 23.5},
		{"board", reads[0].Reading, 0},
		{"inlet", reads[1].Reading, 23.5},
		{"airflow", result.AirFlowCubicMetersPerMinute.Reading, 7.5},
		{"pressure", result.DeltaPressurekPa.Reading, -0.125},
		{"power", result.PowerWatts.Reading, 84.25},
		{"energy", result.EnergykWh.Reading, 1.25},
		{"lifetime energy", result.EnergykWh.LifetimeReading, 5.5},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected a reported %g", tc.name, tc.want)
		}
	}
	heater := result.HeaterSummary
	if heater.TotalPrePowerOnHeatingTimeSeconds == nil || *heater.TotalPrePowerOnHeatingTimeSeconds != 0 ||
		heater.TotalRuntimeHeatingTimeSeconds == nil || *heater.TotalRuntimeHeatingTimeSeconds != 2700000000 {
		t.Fatalf("unexpected heater totals: %+v", heater)
	}
	direct, err := schemas.GetThermalMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != result.ID || direct.TemperatureReadingsCelsiusCount != 3 {
		t.Fatalf("unexpected direct metrics: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{rack, subsystem, metrics, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}

func TestInlineThermalMetricsThenLinked(t *testing.T) {
	const thermal = "/redfish/v1/Chassis/rack/ThermalSubsystem"
	const metrics = thermal + "/Telemetry/summary"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		thermal: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "ThermalMetrics":{"@odata.id":%q,"Id":"summary","PowerWatts":{"Reading":0}}
		}`, metrics)),
		metrics: driveVolumeReply(http.StatusOK, `{"Id":"summary","PowerWatts":{"Reading":45.5}}`),
	}}
	subsystem, err := schemas.GetThermalSubsystem(f, thermal)
	if err != nil {
		t.Fatal(err)
	}
	inline, err := subsystem.ThermalMetrics()
	if err != nil || inline == nil || inline.PowerWatts.Reading == nil || *inline.PowerWatts.Reading != 0 ||
		!slices.Equal(f.calls, []string{thermal}) {
		t.Fatalf("expected inline zero without a new GET: %+v %v %v", inline, err, f.calls)
	}
	linked, err := subsystem.ThermalMetrics()
	if err != nil || linked == nil || linked.PowerWatts.Reading == nil || *linked.PowerWatts.Reading != 45.5 ||
		!slices.Equal(f.calls, []string{thermal, metrics}) {
		t.Fatalf("expected linked reading: %+v %v %v", linked, err, f.calls)
	}
}
