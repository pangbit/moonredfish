package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedCircuitMeasurements(t *testing.T) {
	const path = "/redfish/v1/PowerEquipment/site/Rack/B/Inputs/B"
	const source = "/redfish/v1/PowerEquipment/Sensors/voltage"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		path: driveVolumeReply(http.StatusOK, `{
			"Id":"B","CircuitType":"Mains","NominalVoltage":"AC200To240V","NominalFrequencyHz":50,"RatedCurrentAmps":16.25,
			"Voltage":{"Reading":209.5,"DataSourceUri":"/redfish/v1/PowerEquipment/Sensors/voltage"},
			"CurrentAmps":{"Reading":0},"FrequencyHz":{"Reading":49.8},"PowerWatts":{"Reading":12.3},
			"PowerLoadPercent":{"Reading":null},"EnergykWh":{"Reading":1.25,"LifetimeReading":13},
			"PolyPhaseVoltage":{"Line1ToNeutral":{"Reading":209.5},"Line2ToNeutral":{"Reading":210}},
			"Actions":{"#Circuit.ResetMetrics":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}
		}`),
	}}
	circuit, err := schemas.GetCircuit(f, path)
	if err != nil || circuit == nil || circuit.NominalVoltage != "AC200To240V" ||
		circuit.NominalFrequencyHz == nil || *circuit.NominalFrequencyHz != 50 ||
		circuit.RatedCurrentAmps == nil || *circuit.RatedCurrentAmps != 16.25 ||
		circuit.Voltage.DataSourceURI != source || circuit.PowerLoadPercent.Reading != nil ||
		!slices.Equal(f.calls, []string{path}) {
		t.Fatalf("unexpected circuit ratings, read trace or local telemetry: %+v %v %v", circuit, err, f.calls)
	}
	for _, expected := range []struct {
		actual *float64
		value  float64
	}{
		{circuit.Voltage.Reading, 209.5}, {circuit.CurrentAmps.Reading, 0},
		{circuit.FrequencyHz.Reading, 49.8}, {circuit.PowerWatts.Reading, 12.3},
		{circuit.EnergykWh.Reading, 1.25},
	} {
		if expected.actual == nil || *expected.actual != expected.value {
			t.Fatalf("wrong reported scalar reading: want %g, circuit %+v", expected.value, circuit)
		}
	}
}
