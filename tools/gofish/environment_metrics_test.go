package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisEnvironmentMetrics(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const env = rack + "/Telemetry/environment"
	const sensor = rack + "/Sensors/ambient"
	const limit = rack + "/Controls/limit"
	payload := fmt.Sprintf(`{
	  "Id":"environment",
	  "AbsoluteHumidity":{"Reading":7.25},
	  "AmbientTemperatureCelsius":{"Reading":19.75,"DataSourceUri":%q},
	  "CurrentAmps":{"Reading":3.5},
	  "DewPointCelsius":{"Reading":null},
	  "EnergyJoules":{"Reading":18000},
	  "EnergykWh":{"Reading":0.005},
	  "FanSpeedsPercent":[{"Reading":0,"SpeedRPM":0},{"Reading":42.5,"SpeedRPM":2600}],
	  "FanSpeedsPercent@odata.count":4,
	  "HumidityPercent":{"Reading":40},
	  "PowerLimitWatts":{"SetPoint":900,"DataSourceUri":%q},
	  "PowerLoadPercent":{"Reading":75.25},
	  "PowerWatts":{"Reading":825.5},
	  "TemperatureCelsius":{"Reading":26},
	  "Voltage":{"Reading":230}
	}`, sensor, limit)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"EnvironmentMetrics":{"@odata.id":%q}}`, env)),
		env:  driveVolumeReply(http.StatusOK, payload, payload),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	result, err := chassis.EnvironmentMetrics()
	if err != nil || result == nil {
		t.Fatalf("expected linked environmental metrics: %v", err)
	}
	fans := result.FanSpeedsPercent
	if result.AmbientTemperatureCelsius.DataSourceURI != sensor ||
		result.DewPointCelsius.Reading != nil ||
		result.PowerLimitWatts.DataSourceURI != limit ||
		result.FanSpeedsPercentCount != 4 || len(fans) != 2 {
		t.Fatalf("unexpected source link, null reading or fan count: %+v", result)
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"absolute humidity", result.AbsoluteHumidity.Reading, 7.25},
		{"ambient temperature", result.AmbientTemperatureCelsius.Reading, 19.75},
		{"current", result.CurrentAmps.Reading, 3.5},
		{"joules", result.EnergyJoules.Reading, 18000},
		{"kilowatt-hours", result.EnergykWh.Reading, 0.005},
		{"stopped fan percentage", fans[0].Reading, 0},
		{"running fan percentage", fans[1].Reading, 42.5},
		{"running fan RPM", fans[1].SpeedRPM, 2600},
		{"relative humidity", result.HumidityPercent.Reading, 40},
		{"load percent", result.PowerLoadPercent.Reading, 75.25},
		{"reported power limit", result.PowerLimitWatts.SetPoint, 900},
		{"power", result.PowerWatts.Reading, 825.5},
		{"device temperature", result.TemperatureCelsius.Reading, 26},
		{"voltage", result.Voltage.Reading, 230},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected a reported %g", tc.name, tc.want)
		}
	}
	direct, err := schemas.GetEnvironmentMetrics(f, env)
	if err != nil || direct == nil || direct.ID != result.ID || direct.FanSpeedsPercentCount != 4 {
		t.Fatalf("unexpected direct metrics: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{rack, env, env}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}

func TestSavedEnvironmentPowerLimit(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Telemetry/environment"
	f := savedComputeFixture(t, "power-cooling-locations")
	metrics, err := schemas.GetEnvironmentMetrics(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	limit := metrics.PowerLimitWatts
	if limit.SetPoint == nil || *limit.SetPoint != 900.25 ||
		metrics.PowerWatts.Reading == nil || *metrics.PowerWatts.Reading != 825.5 ||
		limit.Reading == nil || *limit.Reading != 805 ||
		limit.DefaultSetPoint == nil || *limit.DefaultSetPoint != 600 {
		t.Fatal("environment power values differ from the saved fixture")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedChassisThermalProfile(t *testing.T) {
	const uri = "/redfish/v1/Chassis/sled-demo"
	f := savedComputeFixture(t, "power-cooling-locations")
	chassis, err := schemas.GetChassis(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if chassis.EnvironmentalClass != schemas.A3EnvironmentalClass ||
		chassis.ThermalDirection != schemas.FrontToBackThermalDirection || chassis.ThermalManagedByParent {
		t.Fatal("thermal characteristics differ from the saved chassis")
	}
	var saved struct{ ThermalManagedByParent *bool }
	if err := json.Unmarshal(chassis.RawData, &saved); err != nil || saved.ThermalManagedByParent == nil || *saved.ThermalManagedByParent {
		t.Fatal("fixture must explicitly report false for parent thermal management")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedChassisPowerProfile(t *testing.T) {
	const uri = "/redfish/v1/Chassis/sled-demo"
	f := savedComputeFixture(t, "power-cooling-locations")
	chassis, err := schemas.GetChassis(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if chassis.MinPowerWatts == nil || *chassis.MinPowerWatts != 0 ||
		chassis.MaxPowerWatts == nil || *chassis.MaxPowerWatts != 312.75 || chassis.PoweredByParent {
		t.Fatal("total power bounds or parent supply flag differ from the saved chassis")
	}
	var saved struct{ PoweredByParent *bool }
	if err := json.Unmarshal(chassis.RawData, &saved); err != nil || saved.PoweredByParent == nil || *saved.PoweredByParent {
		t.Fatal("fixture must explicitly report false for parent-supplied power")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}
