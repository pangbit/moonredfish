package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedOutletPhases(t *testing.T) {
	const uri = "/redfish/v1/PowerEquipment/RackPDUs/R1/Outlets/7"
	f := savedComputeFixture(t, "power-cooling-locations")
	outlet, err := schemas.GetOutlet(f, uri)
	if err != nil || outlet == nil {
		t.Fatalf("saved outlet: %v", err)
	}
	amps, volts := outlet.PolyPhaseCurrentAmps, outlet.PolyPhaseVoltage
	for _, tc := range []struct {
		key  string
		got  *float64
		want float64
	}{
		{"Line1", amps.Line1.Reading, 0},
		{"Line3", amps.Line3.Reading, 4.125},
		{"Line1ToLine2", volts.Line1ToLine2.Reading, 403.5},
		{"Line1ToNeutral", volts.Line1ToNeutral.Reading, 230.25},
		{"Line3ToLine1", volts.Line3ToLine1.Reading, 395.125},
		{"PowerWatts", outlet.PowerWatts.Reading, 38.5},
		{"ApparentVA", outlet.PowerWatts.ApparentVA, 44.25},
		{"EnergykWh", outlet.EnergykWh.Reading, 0},
		{"LifetimeReading", outlet.EnergykWh.LifetimeReading, 93.75},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected %g", tc.key, tc.want)
		}
	}
	if amps.Line2.Reading != nil || amps.Neutral.Reading != nil || volts.Line2ToLine3.Reading != nil ||
		volts.Line2ToNeutral.Reading != nil || volts.Line3ToNeutral.Reading != nil ||
		outlet.CurrentAmps.Reading != nil || outlet.Voltage.Reading != nil {
		t.Error("unexpected reading for an unreported measurement")
	}
	if amps.Line1.DataSourceURI != "/redfish/v1/PowerEquipment/RackPDUs/R1/Sensors/outlet7-a1" ||
		volts.Line1ToLine2.DataSourceURI != "/redfish/v1/PowerEquipment/RackPDUs/R1/Sensors/outlet7-v12" ||
		outlet.PowerWatts.DataSourceURI != "/redfish/v1/PowerEquipment/RackPDUs/R1/Sensors/outlet7-power" ||
		outlet.EnergykWh.DataSourceURI != "/redfish/v1/PowerEquipment/RackPDUs/R1/Sensors/outlet7-energy" ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatal("unexpected sensor source or additional read")
	}
}

func TestReportedOutletState(t *testing.T) {
	const base = "/redfish/v1/PowerEquipment/RackPDUs/R1/Outlets/"
	f := savedComputeFixture(t, "power-cooling-locations")
	changing, err := schemas.GetOutlet(f, base+"7")
	if err != nil {
		t.Fatal(err)
	}
	idle, err := schemas.GetOutlet(f, base+"8")
	if err != nil {
		t.Fatal(err)
	}
	if changing.ElectricalContext != schemas.Line1ToNeutralElectricalContext ||
		!slices.Equal(changing.ElectricalConsumerNames, []string{"Demo shelf B", "/redfish/v1/Systems/demo-label-only", "", "Demo shelf B"}) ||
		idle.ElectricalContext != "" || idle.ElectricalConsumerNames == nil || len(idle.ElectricalConsumerNames) != 0 {
		t.Fatal("unexpected outlet conductor combination or consumer names")
	}
	if changing.UserLabel != "Demo outlet 7" || changing.PowerState != schemas.OnOutletPowerState || !changing.PowerStateInTransition {
		t.Fatal("unexpected label, power state or transition on outlet 7")
	}
	if idle.UserLabel != "" || idle.PowerState != schemas.OnOutletPowerState || idle.PowerStateInTransition ||
		idle.PowerLoadPercent.Reading == nil || *idle.PowerLoadPercent.Reading != 0 ||
		idle.PowerWatts.Reading == nil || *idle.PowerWatts.Reading != 0 {
		t.Fatal("unexpected state or load on idle outlet 8")
	}
	if !slices.Equal(f.calls, []string{base + "7", base + "8"}) {
		t.Fatalf("unexpected outlet reads: %v", f.calls)
	}
}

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
