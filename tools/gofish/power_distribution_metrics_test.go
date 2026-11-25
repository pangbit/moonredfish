package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerDistributionReportedMetrics(t *testing.T) {
	const owner = "/redfish/v1/PowerEquipment/site/Rack/B"
	const metrics, watts, energy = owner + "/Telemetry/live", owner + "/Sensors/total-watts", owner + "/Sensors/energy"
	live := `{"Id":"live","PowerWatts":{"Reading":215,"ApparentVA":null},"EnergykWh":null}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","PowerCapacityVA":6000,"Metrics":{"@odata.id":%q,"Id":"live",
			"PowerWatts":{"Reading":0,"ApparentVA":125.5,"DataSourceUri":%q},
			"EnergykWh":{"Reading":0.25,"LifetimeReading":25.5,"DataSourceUri":%q},
			"PowerLoadPercent":{"Reading":3.25},"TemperatureCelsius":{"Reading":31.2},"AmbientTemperatureCelsius":null,
			"HumidityPercent":{"Reading":41},"AbsoluteHumidity":{"Reading":8.2},
			"Actions":{"#PowerDistributionMetrics.ResetMetrics":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}}
		}`, metrics, watts, energy)),
		metrics: driveVolumeReply(http.StatusOK, live, live),
	}}
	unit, err := schemas.GetPowerDistribution(f, owner)
	if err != nil || unit == nil || unit.PowerCapacityVA == nil || *unit.PowerCapacityVA != 6000 {
		t.Fatalf("unexpected device rating: %+v %v", unit, err)
	}
	inline, err := unit.Metrics()
	if err != nil || inline == nil || inline.PowerWatts.DataSourceURI != watts || inline.EnergykWh.DataSourceURI != energy ||
		inline.AmbientTemperatureCelsius.Reading != nil || !slices.Equal(f.calls, []string{owner}) {
		t.Fatalf("expected inline owner measurements without sensor requests: %+v %v", inline, err)
	}
	for _, options := range []struct {
		got  *float64
		want float64
	}{
		{inline.PowerWatts.Reading, 0}, {inline.PowerWatts.ApparentVA, 125.5},
		{inline.EnergykWh.Reading, 0.25}, {inline.EnergykWh.LifetimeReading, 25.5},
		{inline.PowerLoadPercent.Reading, 3.25}, {inline.TemperatureCelsius.Reading, 31.2},
		{inline.HumidityPercent.Reading, 41}, {inline.AbsoluteHumidity.Reading, 8.2},
	} {
		if options.got == nil || *options.got != options.want {
			t.Fatalf("wrong measurement: expected %g, fixture %+v", options.want, inline)
		}
	}
	fresh, err := unit.Metrics()
	if err != nil || fresh == nil || fresh.PowerWatts.Reading == nil || *fresh.PowerWatts.Reading != 215 ||
		fresh.PowerWatts.ApparentVA != nil || fresh.EnergykWh.LifetimeReading != nil {
		t.Fatalf("unexpected metrics on explicit refresh: %+v %v", fresh, err)
	}
	direct, err := schemas.GetPowerDistributionMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != "live" {
		t.Fatalf("unexpected direct metrics: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{owner, metrics, metrics}) {
		t.Fatalf("unexpected sensor or reset endpoint request: %v", f.calls)
	}
}
