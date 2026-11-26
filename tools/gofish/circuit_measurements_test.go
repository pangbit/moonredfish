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
	if c.BreakerState != schemas.NormalBreakerStates || c.PowerState != schemas.OnPowerState || !c.PowerStateInTransition {
		t.Fatal("unexpected saved breaker state, power state or delayed transition")
	}
	if c.UserLabel != "Demo circuit A" || !c.CriticalCircuit || c.ElectricalSourceName != "Demo feed 02" {
		t.Fatal("unexpected saved circuit label, critical designation or upstream source name")
	}
	if c.PhaseWiringType != schemas.ThreePhase5WirePhaseWiringType || c.VoltageType != schemas.ACVoltageType ||
		c.PlugType != schemas.IEC60309516P6PlugType || c.NominalVoltage != schemas.AC400VNominalVoltageType {
		t.Fatal("unexpected circuit wiring, voltage type, plug or nominal voltage")
	}
	if c.ElectricalContext != schemas.TotalElectricalContext ||
		!slices.Equal(c.ElectricalConsumerNames, []string{"Demo rack Z", "", "Demo rack A", "Demo rack Z"}) {
		t.Fatal("unexpected circuit conductor combination or consumer names")
	}
	amps, volts := c.PolyPhaseCurrentAmps, c.PolyPhaseVoltage
	power, energy := c.PolyPhasePowerWatts, c.PolyPhaseEnergykWh
	for _, tc := range []struct {
		key  string
		got  *float64
		want float64
	}{
		{"Line2", amps.Line2.Reading, 7.25},
		{"Neutral", amps.Neutral.Reading, 0},
		{"current imbalance (%)", c.UnbalancedCurrentPercent.Reading, 0},
		{"voltage imbalance (%)", c.UnbalancedVoltagePercent.Reading, 1.625},
		{"Line1ToLine2", volts.Line1ToLine2.Reading, 397.25},
		{"Line1ToNeutral", volts.Line1ToNeutral.Reading, 229.5},
		{"Line2ToLine3", volts.Line2ToLine3.Reading, 398.5},
		{"Line3ToLine1", volts.Line3ToLine1.Reading, 399.75},
		{"Line1ToLine2 W", power.Line1ToLine2.Reading, 81.25},
		{"Line1ToLine2 VA", power.Line1ToLine2.ApparentVA, 92.5},
		{"Line1ToNeutral W", power.Line1ToNeutral.Reading, 0},
		{"Line1ToNeutral VA", power.Line1ToNeutral.ApparentVA, 0.5},
		{"Line3ToNeutral VA", power.Line3ToNeutral.ApparentVA, 13.5},
		{"Line1ToLine2 kWh", energy.Line1ToLine2.Reading, 0},
		{"Line1ToLine2 lifetime kWh", energy.Line1ToLine2.LifetimeReading, 640.75},
		{"Line1ToNeutral kWh", energy.Line1ToNeutral.Reading, 2.75},
		{"Line2ToLine3 kWh", energy.Line2ToLine3.Reading, 9.5},
		{"Line2ToNeutral kWh", energy.Line2ToNeutral.Reading, 1.25},
		{"Line3ToNeutral lifetime kWh", energy.Line3ToNeutral.LifetimeReading, 0},
		{"PowerWatts", c.PowerWatts.Reading, 475},
		{"EnergykWh", c.EnergykWh.Reading, 121.75},
		{"scalar ApparentVA", c.PowerWatts.ApparentVA, 510},
		{"scalar LifetimeReading", c.EnergykWh.LifetimeReading, 3850},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected %g", tc.key, tc.want)
		}
	}
	if amps.Line1.Reading != nil || amps.Line3.Reading != nil || volts.Line2ToNeutral.Reading != nil ||
		volts.Line3ToNeutral.Reading != nil || c.CurrentAmps.Reading != nil || c.Voltage.Reading != nil {
		t.Error("unexpected reading for an unavailable measurement")
	}
	if power.Line2ToLine3.Reading != nil || power.Line2ToNeutral.Reading != nil ||
		power.Line3ToLine1.Reading != nil || power.Line3ToNeutral.Reading != nil ||
		energy.Line1ToNeutral.LifetimeReading != nil || energy.Line3ToLine1.Reading != nil ||
		energy.Line3ToNeutral.Reading != nil {
		t.Error("unexpected value for an unavailable power or energy reading")
	}
	if power.Line1ToLine2.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/circuit-a-w12" ||
		energy.Line1ToLine2.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/circuit-a-kwh12" {
		t.Error("unexpected power or energy sensor source")
	}
	if c.UnbalancedCurrentPercent.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/circuit-a-current-imbalance" ||
		c.UnbalancedVoltagePercent.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/circuit-a-voltage-imbalance" {
		t.Error("unexpected source on the saved imbalance readings")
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
			"BreakerState":"FutureBreaker","PowerState":"FuturePower","PowerStateInTransition":false,
			"UserLabel":"","CriticalCircuit":false,"ElectricalSourceName":"","ElectricalSourceManagerURI":"urn:example:demo-manager",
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
		circuit.BreakerState != "FutureBreaker" || circuit.PowerState != "FuturePower" || circuit.PowerStateInTransition ||
		circuit.UserLabel != "" || circuit.CriticalCircuit || circuit.ElectricalSourceName != "" ||
		circuit.PhaseWiringType != "" || circuit.VoltageType != "" || circuit.PlugType != "" ||
		circuit.ElectricalContext != "" || circuit.ElectricalConsumerNames != nil ||
		circuit.UnbalancedCurrentPercent.Reading != nil || circuit.UnbalancedVoltagePercent.Reading != nil ||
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
