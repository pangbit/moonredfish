package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerSupplyOutputRailIndices(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
	f := savedComputeFixture(t, "power-cooling-locations")
	supply, err := schemas.GetPowerSupplyUnit(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	rails := supply.OutputRails
	equal := func(p *float64, want float64) bool { return p != nil && *p == want }
	if len(rails) != 3 || rails[0].NominalVoltage != nil || rails[0].PhysicalContext != "Backplane" ||
		!equal(rails[1].NominalVoltage, 5) || rails[1].PhysicalContext != "StorageDevice" ||
		!equal(rails[2].NominalVoltage, 12) || rails[2].PhysicalContext != "SystemBoard" {
		t.Fatal("unexpected declared output rail positions")
	}
	metrics, err := supply.Metrics()
	if err != nil || metrics == nil {
		t.Fatalf("declared metrics: %v", err)
	}
	amps, watts, volts := metrics.RailCurrentAmps, metrics.RailPowerWatts, metrics.RailVoltage
	if len(amps) != 2 || amps[0].Reading != nil || !equal(amps[1].Reading, 0) ||
		len(watts) != 4 || watts[0].Reading != nil || !equal(watts[1].Reading, 8.5) ||
		!equal(watts[2].Reading, 19.25) || !equal(watts[3].Reading, 1.75) ||
		len(volts) != 3 || volts[0].Reading != nil || !equal(volts[1].Reading, 5.1) || !equal(volts[2].Reading, 11.9) ||
		!equal(metrics.OutputPowerWatts.Reading, 62.75) {
		t.Fatal("unexpected saved rail readings or PSU total")
	}
	if !slices.Equal(f.calls, []string{uri, uri + "/Telemetry/sample"}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestPowerSupplyInputPhases(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
	f := savedComputeFixture(t, "power-cooling-locations")
	supply, err := schemas.GetPowerSupplyUnit(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	m, err := supply.Metrics()
	if err != nil || m == nil {
		t.Fatalf("declared metrics: %v", err)
	}
	c, v := m.PolyPhaseCurrentAmps, m.PolyPhaseVoltage
	power, energy := m.PolyPhasePowerWatts, m.PolyPhaseEnergykWh
	for _, tc := range []struct {
		key  string
		got  *float64
		want float64
	}{
		{"Line1", c.Line1.Reading, 0},
		{"Line1ToLine2", v.Line1ToLine2.Reading, 400.25},
		{"Line1ToNeutral", v.Line1ToNeutral.Reading, 231.5},
		{"Line2ToLine3", v.Line2ToLine3.Reading, 399.5},
		{"Line3ToLine1", v.Line3ToLine1.Reading, 401.75},
		{"Line3ToNeutral", v.Line3ToNeutral.Reading, 232},
		{"InputCurrentAmps", m.InputCurrentAmps.Reading, 11.25},
		{"InputVoltage", m.InputVoltage.Reading, 235},
		{"power Line1ToLine2", power.Line1ToLine2.Reading, 247.5},
		{"power Line1ToNeutral", power.Line1ToNeutral.Reading, 0},
		{"energy Line1ToLine2", energy.Line1ToLine2.Reading, 0},
		{"energy Line1ToNeutral", energy.Line1ToNeutral.Reading, 14.5},
		{"energy Line2ToLine3", energy.Line2ToLine3.Reading, 62.25},
		{"energy Line2ToNeutral", energy.Line2ToNeutral.Reading, 3.125},
		{"energy Line3ToLine1", energy.Line3ToLine1.Reading, 41.75},
		{"energy Line3ToNeutral", energy.Line3ToNeutral.Reading, 6.25},
		{"InputPowerWatts", m.InputPowerWatts.Reading, 880},
		{"EnergykWh", m.EnergykWh.Reading, 1500.25},
		{"supply input VA", m.InputPowerWatts.ApparentVA, 931.5},
		{"supply output VA", m.OutputPowerWatts.ApparentVA, 70.25},
		{"supply lifetime kWh", m.EnergykWh.LifetimeReading, 4123.5},
		{"phase Line1ToNeutral VA", power.Line1ToNeutral.ApparentVA, 0},
		{"phase Line3ToNeutral VA", power.Line3ToNeutral.ApparentVA, 24},
		{"phase Line1ToLine2 lifetime kWh", energy.Line1ToLine2.LifetimeReading, 704.5},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected %g", tc.key, tc.want)
		}
	}
	if len(m.RailPowerWatts) != 4 || m.RailPowerWatts[0].ApparentVA == nil || *m.RailPowerWatts[0].ApparentVA != 4.5 ||
		m.RailPowerWatts[1].ApparentVA != nil || m.RailPowerWatts[2].ApparentVA == nil || *m.RailPowerWatts[2].ApparentVA != 21 ||
		m.RailPowerWatts[3].ApparentVA != nil || energy.Line3ToLine1.LifetimeReading != nil {
		t.Error("unexpected rail apparent power or phase lifetime energy")
	}
	if power.Line1ToNeutral.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/input-power-l1n" ||
		energy.Line1ToNeutral.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/input-energy-l1n" ||
		power.Line2ToLine3.Reading != nil || power.Line2ToNeutral.Reading != nil ||
		power.Line3ToLine1.Reading != nil || power.Line3ToNeutral.Reading != nil {
		t.Error("unexpected phase power or energy excerpt")
	}
	if c.Line1.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/input-l1" ||
		c.Line2.Reading != nil || c.Line3.Reading != nil || c.Neutral.Reading != nil || v.Line2ToNeutral.Reading != nil {
		t.Error("unexpected saved phase source or unreported reading")
	}
	if !slices.Equal(f.calls, []string{uri, uri + "/Telemetry/sample"}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestPowerSupplyMetricsInventory(t *testing.T) {
	const supply = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B"
	const metrics = supply + "/Telemetry/live"
	const rail = supply + "/Sensors/rail1"
	payload := fmt.Sprintf(`{
	  "Id":"live",
	  "EnergykWh":{"Reading":2.5},
	  "FanSpeedPercent":{"Reading":39},
	  "FanSpeedsPercent":[{"Reading":0},{"Reading":44.5}],
	  "FanSpeedsPercent@odata.count":2,
	  "FrequencyHz":{"Reading":50},
	  "InputCurrentAmps":{"Reading":2.75},
	  "InputPowerWatts":{"Reading":632.5},
	  "InputVoltage":{"Reading":230},
	  "OutputPowerWatts":{"Reading":580.25},
	  "RailCurrentAmps":[{"Reading":40.5},{"Reading":null}],
	  "RailCurrentAmps@odata.count":2,
	  "RailPowerWatts":[{"Reading":486,"DataSourceUri":%q},{"Reading":0}],
	  "RailPowerWatts@odata.count":2,
	  "RailVoltage":[{"Reading":12},{"Reading":5.1}],
	  "RailVoltage@odata.count":2,
	  "PolyPhaseCurrentAmps":{"Line1":{"Reading":2.75}},
	  "TemperatureCelsius":{"Reading":42.25},
	  "Status":{"Health":"Warning"}
	}`, rail)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		supply: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","PowerCapacityWatts":1600,"Status":{"Health":"OK"},"Metrics":{"@odata.id":%q}
		}`, metrics)),
		metrics: driveVolumeReply(http.StatusOK, payload, payload),
	}}
	unit, err := schemas.GetPowerSupplyUnit(f, supply)
	if err != nil {
		t.Fatal(err)
	}
	got, err := unit.Metrics()
	if err != nil || got == nil {
		t.Fatalf("expected the advertised metrics: %v", err)
	}
	if unit.PowerCapacityWatts == nil || *unit.PowerCapacityWatts != 1600 ||
		unit.Status.Health != "OK" || got.Status.Health != "Warning" {
		t.Fatalf("unexpected capacity or health: %+v %+v", unit, got)
	}
	if len(got.FanSpeedsPercent) != 2 || got.FanSpeedsPercentCount != 2 ||
		len(got.RailCurrentAmps) != 2 || got.RailCurrentAmpsCount != 2 ||
		len(got.RailPowerWatts) != 2 || got.RailPowerWattsCount != 2 ||
		len(got.RailVoltage) != 2 || got.RailVoltageCount != 2 ||
		got.RailCurrentAmps[1].Reading != nil || got.RailPowerWatts[0].DataSourceURI != rail {
		t.Fatalf("unexpected fan or output rails: %+v", got)
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"energy", got.EnergykWh.Reading, 2.5},
		{"single fan", got.FanSpeedPercent.Reading, 39},
		{"first fan", got.FanSpeedsPercent[0].Reading, 0},
		{"second fan", got.FanSpeedsPercent[1].Reading, 44.5},
		{"frequency", got.FrequencyHz.Reading, 50},
		{"input current", got.InputCurrentAmps.Reading, 2.75},
		{"input power", got.InputPowerWatts.Reading, 632.5},
		{"input voltage", got.InputVoltage.Reading, 230},
		{"output power", got.OutputPowerWatts.Reading, 580.25},
		{"first rail current", got.RailCurrentAmps[0].Reading, 40.5},
		{"first rail power", got.RailPowerWatts[0].Reading, 486},
		{"second rail power", got.RailPowerWatts[1].Reading, 0},
		{"first rail voltage", got.RailVoltage[0].Reading, 12},
		{"second rail voltage", got.RailVoltage[1].Reading, 5.1},
		{"temperature", got.TemperatureCelsius.Reading, 42.25},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected reported value %g", tc.name, tc.want)
		}
	}
	direct, err := schemas.GetPowerSupplyMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != got.ID || direct.RailVoltageCount != 2 {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{supply, metrics, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
