package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedOutletMeasurements(t *testing.T) {
	const path = "/redfish/v1/PowerEquipment/site/Rack/B/Receptacles/B"
	const source = "/redfish/v1/PowerEquipment/Sensors/receptacle-voltage"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		path: driveVolumeReply(http.StatusOK, `{
			"Id":"B","OutletType":"IEC_60320_C13","NominalVoltage":"AC230V","RatedCurrentAmps":9.5,
			"Voltage":{"Reading":227.5,"DataSourceUri":"/redfish/v1/PowerEquipment/Sensors/receptacle-voltage"},
			"CurrentAmps":{"Reading":0},"FrequencyHz":{"Reading":49.95},"PowerWatts":{"Reading":0},
			"PowerLoadPercent":{"Reading":null},"EnergykWh":{"Reading":2.25},"PowerState":"Off",
			"Actions":{"#Outlet.ResetMetrics":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}
		}`),
	}}
	item, err := schemas.GetOutlet(f, path)
	if err != nil || item == nil || item.NominalVoltage != "AC230V" || item.RatedCurrentAmps == nil ||
		*item.RatedCurrentAmps != 9.5 || item.Voltage.DataSourceURI != source ||
		item.PowerLoadPercent.Reading != nil || !slices.Equal(f.calls, []string{path}) {
		t.Fatalf("unexpected outlet metadata or requests: %+v %v %v", item, err, f.calls)
	}
	for _, expected := range []struct {
		actual *float64
		value  float64
	}{
		{item.Voltage.Reading, 227.5}, {item.CurrentAmps.Reading, 0},
		{item.FrequencyHz.Reading, 49.95}, {item.PowerWatts.Reading, 0},
		{item.EnergykWh.Reading, 2.25},
	} {
		if expected.actual == nil || *expected.actual != expected.value {
			t.Fatalf("wrong native outlet reading, expected %g", expected.value)
		}
	}
}
