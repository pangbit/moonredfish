package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerSubsystemBatteryInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const power = rack + "/PowerSubsystem"
	const batteries = power + "/EnergyStorage"
	const page2 = batteries + "?$skiptoken=opaque-2"
	const first, missing, last = batteries + "/B", batteries + "/unavailable", batteries + "/A"
	const sensor = rack + "/Sensors/battery-health"
	aBody := `{"Id":"A","EnergyStorageType":"Supercapacitor","ChargeState":"Idle","CapacityActualWattHours":0,"CapacityRatedWattHours":null,"StateOfHealthPercent":{"Reading":null},"Status":{"Health":"Warning"}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PowerSubsystem":{"@odata.id":%q}}`, power)),
		power:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Batteries":{"@odata.id":%q}}`, batteries)),
		batteries: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, page2)),
		page2:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","BatteryChemistryType":"LithiumIon","EnergyStorageType":"Battery","ChargeState":"Charging",
		  "CapacityActualAmpHours":6.75,"CapacityActualWattHours":81,"CapacityRatedAmpHours":8,"CapacityRatedWattHours":96,
		  "NominalOutputVoltage":12,"MaxChargeVoltage":13.5,"MaxChargeRateAmps":1.75,"MaxDischargeRateAmps":5.5,
		  "StateOfHealthPercent":{"Reading":84.5,"DataSourceUri":%q},"Status":{"Health":"OK"}
		}`, sensor)),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		last:    driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	subsystem, err := chassis.PowerSubsystem()
	if err != nil {
		t.Fatal(err)
	}
	items, err := subsystem.Batteries()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one member error, got %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected inventory order: %+v", items)
	}
	b, a := items[0], items[1]
	if b.ChargeState != "Charging" || b.BatteryChemistryType != "LithiumIon" ||
		b.EnergyStorageType != "Battery" || b.Status.Health != "OK" ||
		b.StateOfHealthPercent.DataSourceURI != sensor || a.ChargeState != "Idle" ||
		a.EnergyStorageType != "Supercapacitor" || a.CapacityRatedWattHours != nil ||
		a.StateOfHealthPercent.Reading != nil || a.Status.Health != "Warning" {
		t.Fatalf("unexpected inventory metadata: %+v %+v", b, a)
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"actual amp-hours", b.CapacityActualAmpHours, 6.75},
		{"actual watt-hours", b.CapacityActualWattHours, 81},
		{"rated amp-hours", b.CapacityRatedAmpHours, 8},
		{"rated watt-hours", b.CapacityRatedWattHours, 96},
		{"nominal voltage", b.NominalOutputVoltage, 12},
		{"charge voltage", b.MaxChargeVoltage, 13.5},
		{"charge current", b.MaxChargeRateAmps, 1.75},
		{"discharge current", b.MaxDischargeRateAmps, 5.5},
		{"state of health", b.StateOfHealthPercent.Reading, 84.5},
		{"zero actual capacity", a.CapacityActualWattHours, 0},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected reported value %g", tc.name, tc.want)
		}
	}
	direct, err := schemas.GetBattery(f, last)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{rack, power, batteries, page2, first, missing, last, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
