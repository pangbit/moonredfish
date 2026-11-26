package main

import (
	"encoding/json"
	"os"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedPowerSupplyAndFanLocations(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const supplies = rack + "/PowerSubsystem/PowerSupplies/"
	const fans = rack + "/ThermalSubsystem/Fans/"
	data, err := os.ReadFile("../fixtures/power-cooling-locations.json")
	if err != nil {
		t.Fatal(err)
	}
	var saved struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &saved); err != nil {
		t.Fatal(err)
	}
	decode := func(uri string, out any) {
		t.Helper()
		if err := json.Unmarshal(saved.Resources[uri], out); err != nil {
			t.Fatalf("decode %s: %v", uri, err)
		}
	}
	check := func(name string, location schemas.Location, label, context string) {
		t.Helper()
		if location.PartLocation.ServiceLabel != label || location.PartLocationContext != context {
			t.Errorf("%s: got label %q, context %q; want %q, %q", name, location.PartLocation.ServiceLabel, location.PartLocationContext, label, context)
		}
	}
	var owner schemas.Chassis
	var unit, missingUnit schemas.PowerSupplyUnit
	var fan, missingFan schemas.Fan
	var power schemas.Power
	var thermal schemas.Thermal
	decode(rack, &owner)
	decode(supplies+"1", &unit)
	decode(supplies+"2", &missingUnit)
	decode(fans+"1", &fan)
	decode(fans+"2", &missingFan)
	decode(rack+"/Power", &power)
	decode(rack+"/Thermal", &thermal)
	check("chassis", owner.Location, "RACK-4", "Room 4")
	if unit.Status.State != "Absent" {
		t.Fatal("expected an absent supply with a reported bay")
	}
	check("standalone supply", unit.Location, " PSU 1 ", "Rear cage")
	check("standalone fan", fan.Location, "FAN 1", "Front tray")
	check("supply with omitted location", missingUnit.Location, "", "")
	check("fan with omitted location", missingFan.Location, "", "")
	if len(power.PowerSupplies) != 2 || len(thermal.Fans) != 2 {
		t.Fatal("expected two legacy members of each kind")
	}
	check("embedded supply", power.PowerSupplies[0].Location, "PSU old", "Legacy rear")
	check("embedded fan", thermal.Fans[0].Location, "FAN old", "Legacy front")
	check("embedded supply with null location", power.PowerSupplies[1].Location, "", "")
	check("embedded fan with omitted location", thermal.Fans[1].Location, "", "")
}
