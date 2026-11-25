package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCoolingUnitReservoirInventory(t *testing.T) {
	const owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
	const reservoirs = owner + "/Vessels"
	const next = reservoirs + "?$skiptoken=second"
	const b, missing, a = reservoirs + "/B", reservoirs + "/unavailable", reservoirs + "/A"
	const level, pressure = owner + "/Sensors/level", owner + "/Sensors/pressure"
	empty := `{"Id":"A","CapacityLiters":0,"FluidLevelPercent":null}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Reservoirs":{"@odata.id":%q}}`, reservoirs)),
		reservoirs: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, missing, next)),
		next:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","ReservoirType":"Inline","Manufacturer":"Demo Cooling","Model":"Tank-L","PartNumber":"DEMO-TANK","SerialNumber":"DEMO-TANK-B",
			"PhysicalContext":"LiquidInlet","CapacityLiters":47.25,"FluidLevelPercent":{"Reading":36.5,"DataSourceUri":%q},"FluidLevelStatus":"Warning",
			"InternalPressurekPa":{"Reading":0,"DataSourceUri":%q},"Status":{"Health":"OK"},
			"Assembly":{"@odata.id":"/redfish/v1/Assembly/ignored"},"Filters":{"@odata.id":"/redfish/v1/Filters/ignored"}
		}`, level, pressure)),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		a:       driveVolumeReply(http.StatusOK, empty, empty),
	}}
	unit, err := schemas.GetCoolingUnit(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := unit.Reservoirs()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected unavailable reservoir by URI: %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected reservoir service order: %+v", items)
	}
	first, last := items[0], items[1]
	if first.ReservoirType != "Inline" || first.Manufacturer != "Demo Cooling" || first.Model != "Tank-L" ||
		first.PartNumber != "DEMO-TANK" || first.SerialNumber != "DEMO-TANK-B" || first.PhysicalContext != "LiquidInlet" ||
		first.CapacityLiters == nil || *first.CapacityLiters != 47.25 ||
		first.FluidLevelPercent.Reading == nil || *first.FluidLevelPercent.Reading != 36.5 || first.FluidLevelPercent.DataSourceURI != level ||
		first.FluidLevelStatus != "Warning" || first.Status.Health != "OK" ||
		first.InternalPressurekPa.Reading == nil || *first.InternalPressurekPa.Reading != 0 || first.InternalPressurekPa.DataSourceURI != pressure ||
		last.CapacityLiters == nil || *last.CapacityLiters != 0 || last.FluidLevelPercent.Reading != nil {
		t.Fatalf("unexpected reservoir observations: %+v %+v", first, last)
	}
	direct, err := schemas.GetReservoir(f, a)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("unexpected directly read reservoir: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, reservoirs, next, b, missing, a, a}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
