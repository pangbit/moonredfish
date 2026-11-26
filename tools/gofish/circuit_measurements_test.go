package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCircuitPhaseReadings(t *testing.T) {
	const uri = "/redfish/v1/PowerEquipment/RackPDUs/R1/Mains/A"
	f := savedComputeFixture(t, "power-cooling-locations")
	c, err := schemas.GetCircuit(f, uri)
	if err != nil || c == nil {
		t.Fatalf("saved circuit: %v", err)
	}
	amps, volts := c.PolyPhaseCurrentAmps, c.PolyPhaseVoltage
	for _, tc := range []struct {
		key  string
		got  *float64
		want float64
	}{
		{"Line2", amps.Line2.Reading, 7.25},
		{"Neutral", amps.Neutral.Reading, 0},
		{"Line1ToLine2", volts.Line1ToLine2.Reading, 397.25},
		{"Line1ToNeutral", volts.Line1ToNeutral.Reading, 229.5},
		{"Line2ToLine3", volts.Line2ToLine3.Reading, 398.5},
		{"Line3ToLine1", volts.Line3ToLine1.Reading, 399.75},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected %g", tc.key, tc.want)
		}
	}
	if amps.Line1.Reading != nil || amps.Line3.Reading != nil || volts.Line2ToNeutral.Reading != nil ||
		volts.Line3ToNeutral.Reading != nil || c.CurrentAmps.Reading != nil || c.Voltage.Reading != nil {
		t.Error("unexpected reading for an unavailable measurement")
	}
	if amps.Line2.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/circuit-a-line2" ||
		volts.Line1ToLine2.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/circuit-a-v12" ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatal("unexpected sensor source or additional read")
	}
}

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
