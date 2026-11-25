package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestBatteryMetricsInventory(t *testing.T) {
	const battery = "/redfish/v1/Chassis/rack/PowerSubsystem/EnergyStorage/B"
	const metrics = battery + "/Telemetry/live"
	const sensor = battery + "/Sensors/charge"
	payload := fmt.Sprintf(`{
	  "Id":"live",
	  "ChargePercent":{"Reading":67.5,"DataSourceUri":%q},
	  "StoredChargeAmpHours":{"Reading":5.25},
	  "StoredEnergyWattHours":{"Reading":63},
	  "CellVoltages":[{"Reading":3.6},{"Reading":3.65}],
	  "CellVoltages@odata.count":3,
	  "InputCurrentAmps":{"Reading":1.25},
	  "InputVoltage":{"Reading":13.2},
	  "OutputCurrentAmps":[{"Reading":0},{"Reading":null}],
	  "OutputCurrentAmps@odata.count":2,
	  "OutputVoltages":[{"Reading":12.1},{"Reading":5.0}],
	  "OutputVoltages@odata.count":2,
	  "TemperatureCelsius":{"Reading":27.75},
	  "DischargeCycles":17.5,
	  "CRate":0.16,
	  "ERate":0.17,
	  "Status":{"Health":"OK"}
	}`, sensor)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		battery: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","ChargeState":"Charging","CapacityRatedAmpHours":8,"CapacityRatedWattHours":96,"Metrics":{"@odata.id":%q}
		}`, metrics)),
		metrics: driveVolumeReply(http.StatusOK, payload, payload),
	}}
	unit, err := schemas.GetBattery(f, battery)
	if err != nil {
		t.Fatal(err)
	}
	got, err := unit.Metrics()
	if err != nil || got == nil {
		t.Fatalf("expected advertised battery metrics: %v", err)
	}
	if unit.ChargeState != "Charging" || unit.CapacityRatedWattHours == nil ||
		*unit.CapacityRatedWattHours != 96 || got.ChargePercent.DataSourceURI != sensor || got.Status.Health != "OK" {
		t.Fatalf("unexpected inventory or metrics metadata: %+v %+v", unit, got)
	}
	if len(got.CellVoltages) != 2 || got.CellVoltagesCount != 3 ||
		len(got.OutputCurrentAmps) != 2 || got.OutputCurrentAmpsCount != 2 ||
		len(got.OutputVoltages) != 2 || got.OutputVoltagesCount != 2 || got.OutputCurrentAmps[1].Reading != nil {
		t.Fatalf("unexpected output arrays: %+v", got)
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"charge", got.ChargePercent.Reading, 67.5},
		{"stored charge", got.StoredChargeAmpHours.Reading, 5.25},
		{"stored energy", got.StoredEnergyWattHours.Reading, 63},
		{"first cell voltage", got.CellVoltages[0].Reading, 3.6},
		{"second cell voltage", got.CellVoltages[1].Reading, 3.65},
		{"input current", got.InputCurrentAmps.Reading, 1.25},
		{"input voltage", got.InputVoltage.Reading, 13.2},
		{"first output current", got.OutputCurrentAmps[0].Reading, 0},
		{"first output voltage", got.OutputVoltages[0].Reading, 12.1},
		{"second output voltage", got.OutputVoltages[1].Reading, 5},
		{"temperature", got.TemperatureCelsius.Reading, 27.75},
		{"cycles", got.DischargeCycles, 17.5},
		{"C-rate", got.CRate, 0.16},
		{"E-rate", got.ERate, 0.17},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected reported value %g", tc.name, tc.want)
		}
	}
	direct, err := schemas.GetBatteryMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != got.ID || direct.CellVoltagesCount != 3 {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{battery, metrics, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
