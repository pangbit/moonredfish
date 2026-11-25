package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCoolingUnitDeclaredRedundancy(t *testing.T) {
	const owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
	const standby = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
	const supply, outlet = owner + "/Supply/0", owner + "/Return/0"
	const strainer, pump = owner + "/Strainers/B", owner + "/PumpRack/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","Status":{"Health":"OK"},
			"CoolingUnitRedundancy":[{"GroupName":"Shared load","RedundancyGroup":[{"@odata.id":%q},{"@odata.id":%q}],"Status":{"Health":"Warning"}}],
			"CoolantConnectorRedundancy":[{"GroupName":"Liquid ports","RedundancyGroup":[{"@odata.id":%q},{"@odata.id":%q}],"Status":{"Health":"OK"}}],
			"FilterRedundancy":[{"GroupName":"Strainers","RedundancyGroup":[{"@odata.id":%q}]}],
			"PumpRedundancy":[{"GroupName":"Pump bay","RedundancyGroup":[{"@odata.id":%q}]}]
		}`, owner, standby, outlet, supply, strainer, pump)),
		supply: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"0","@odata.id":%q}`, supply)),
		outlet: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"0","@odata.id":%q}`, outlet)),
	}}
	unit, err := schemas.GetCoolingUnit(f, owner)
	if err != nil || unit == nil || unit.Status.Health != "OK" {
		t.Fatalf("expected declared cooling unit health: %+v %v", unit, err)
	}
	for _, group := range []struct {
		groups       []schemas.RedundantGroup
		name, health string
	}{
		{unit.CoolingUnitRedundancy, "Shared load", "Warning"},
		{unit.CoolantConnectorRedundancy, "Liquid ports", "OK"},
		{unit.FilterRedundancy, "Strainers", ""},
		{unit.PumpRedundancy, "Pump bay", ""},
	} {
		if len(group.groups) != 1 || group.groups[0].GroupName != group.name ||
			string(group.groups[0].Status.Health) != group.health {
			t.Fatalf("unexpected declared group: %+v", group.groups)
		}
	}
	if !slices.Equal(f.calls, []string{owner}) {
		t.Fatalf("decoding redundancy unexpectedly looked up a member: %v", f.calls)
	}
	// The pinned Go model keeps the links private. Its explicit resolver checks
	// the member URIs, separately from the metadata-only comparison above.
	ports, err := unit.CoolantConnectorRedundancy[0].RedundancyGroup(f)
	if err != nil || len(ports) != 2 || ports[0].ODataID != outlet || ports[1].ODataID != supply ||
		ports[0].ID != ports[1].ID {
		t.Fatalf("unexpected distinct member URIs: %+v %v", ports, err)
	}
	reads := slices.Clone(f.calls)
	expected := []string{owner, outlet, supply}
	slices.Sort(reads)
	slices.Sort(expected)
	if !slices.Equal(reads, expected) {
		t.Fatalf("unexpected explicit member retrieval: %v", f.calls)
	}
}
