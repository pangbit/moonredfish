package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestHeaterMeasurements(t *testing.T) {
	const heater = "/redfish/v1/Chassis/rack/ThermalSubsystem/Heaters/B"
	const metrics = heater + "/Telemetry/heating"
	const sensor, temp = heater + "/Sensors/power", heater + "/Sensors/temperature"
	payload := fmt.Sprintf(`{"Id":"heat",
	  "PrePowerOnHeatingTimeSeconds":0,"RuntimeHeatingTimeSeconds":9007199254740993,
	  "PowerWatts":{"Reading":24.75,"DataSourceUri":%q},
	  "TemperatureReadingsCelsius":[{"Reading":25.25,"DataSourceUri":%q},{"Reading":null},{"Reading":0}],
	  "TemperatureReadingsCelsius@odata.count":4
	}`, sensor, temp)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		heater:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"B","Metrics":{"@odata.id":%q}}`, metrics)),
		metrics: driveVolumeReply(http.StatusOK, payload, payload),
	}}
	unit, err := schemas.GetHeater(f, heater)
	if err != nil {
		t.Fatal(err)
	}
	got, err := unit.Metrics()
	if err != nil || got == nil {
		t.Fatalf("expected advertised metrics: %v", err)
	}
	temperatures := got.TemperatureReadingsCelsius
	if got.PrePowerOnHeatingTimeSeconds == nil || *got.PrePowerOnHeatingTimeSeconds != 0 ||
		got.RuntimeHeatingTimeSeconds == nil || int64(*got.RuntimeHeatingTimeSeconds) != 9007199254740993 ||
		got.PowerWatts.Reading == nil || *got.PowerWatts.Reading != 24.75 ||
		got.PowerWatts.DataSourceURI != sensor || got.TemperatureReadingsCelsiusCount != 4 || len(temperatures) != 3 ||
		temperatures[0].Reading == nil || *temperatures[0].Reading != 25.25 || temperatures[0].DataSourceURI != temp ||
		temperatures[1].Reading != nil || temperatures[2].Reading == nil || *temperatures[2].Reading != 0 {
		t.Fatalf("unexpected exact counters or readings: %+v", got)
	}
	direct, err := schemas.GetHeaterMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != got.ID {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{heater, metrics, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
