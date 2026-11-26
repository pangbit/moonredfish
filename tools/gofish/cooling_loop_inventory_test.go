package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedLoopAndUnitCoolant(t *testing.T) {
	const loopURI = "/redfish/v1/ThermalEquipment/CoolingLoops/L1"
	const unitURI = "/redfish/v1/ThermalEquipment/CDUs/U1"
	f := savedComputeFixture(t, "power-cooling-locations")
	loop, err := schemas.GetCoolingLoop(f, loopURI)
	if err != nil {
		t.Fatal(err)
	}
	unit, err := schemas.GetCoolingUnit(f, unitURI)
	if err != nil {
		t.Fatal(err)
	}
	if loop.Name != "Demo primary loop" || loop.UserLabel != "Loop 004" || loop.LocationIndicatorActive {
		t.Fatal("unexpected saved loop name, user label or indicator state")
	}
	a, b := loop.Coolant, unit.Coolant
	if a.CoolantType != schemas.WaterCoolantType || a.AdditiveName != "Sample A" ||
		a.AdditivePercent == nil || *a.AdditivePercent != 1.25 || a.ServiceHours == nil || *a.ServiceHours != 0 ||
		a.RatedServiceHours == nil || *a.RatedServiceHours != 1200.5 {
		t.Fatalf("unexpected saved loop coolant: %+v", a)
	}
	if b.CoolantType != "FutureFluid" || b.AdditiveName != "" || b.AdditivePercent == nil || *b.AdditivePercent != 0 ||
		b.ServiceHours == nil || *b.ServiceHours != 10.75 || b.RatedServiceHours != nil {
		t.Fatalf("unexpected saved unit coolant: %+v", b)
	}
	if a.DensityKgPerCubicMeter == nil || *a.DensityKgPerCubicMeter != 997.25 ||
		a.SpecificHeatkJoulesPerKgK == nil || *a.SpecificHeatkJoulesPerKgK != 4.1875 ||
		a.ServicedDate != "2025-06-18T09:15:30.250+05:30" {
		t.Fatalf("unexpected loop density, specific heat or serviced date: %+v", a)
	}
	if b.DensityKgPerCubicMeter != nil || b.SpecificHeatkJoulesPerKgK != nil || b.ServicedDate != "" {
		t.Fatalf("unexpected unit density, specific heat or serviced date: %+v", b)
	}
	if !slices.Equal(f.calls, []string{loopURI, unitURI}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestThermalEquipmentCoolingLoopInventory(t *testing.T) {
	const equipment = "/redfish/v1/ThermalEquipment/plant"
	const loops = equipment + "/CoolingLoops/current"
	const next = loops + "?$skiptoken=next"
	const first, missing, last = loops + "/B", loops + "/unavailable", loops + "/A"
	const source = equipment + "/Sensors/level"
	aBody := `{"Id":"A","CoolingLoopType":"RowTCS","CoolantLevelPercent":null,"RatedFlowLitersPerMinute":0,"Status":{"Health":"Warning"}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalEquipment":{"@odata.id":%q}}`, equipment)),
		equipment:                  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"CoolingLoops":{"@odata.id":%q}}`, loops)),
		loops:                      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Name":"Demo loop B","UserLabel":"Loop 002","LocationIndicatorActive":true,
		  "Id":"B","CoolingLoopType":"TCS","SupplyEquipmentNames":["Demo CDU 2",null,"","Demo CDU 1"],
		  "ConsumingEquipmentNames":["Demo chassis B","Demo chassis A"],
		  "CoolantLevelPercent":{"Reading":89.5,"DataSourceUri":%q},"CoolantLevelStatus":"OK","CoolantQuality":"Warning",
		  "RatedFlowLitersPerMinute":12.5,"RatedPressurekPa":100,"CoolingManagerURI":"https://cooling-manager.example.invalid",
		  "PrimaryCoolantConnectors":{"@odata.id":%q},"Status":{"Health":"OK"}
		}`, source, first+"/PrimaryCoolantConnectors")),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		last:    driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	subsystem, err := root.ThermalEquipment()
	if err != nil {
		t.Fatal(err)
	}
	items, err := subsystem.CoolingLoops()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected unavailable cooling loop by URI: %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected loop order: %+v", items)
	}
	b, a := items[0], items[1]
	if b.UserLabel != "Loop 002" || !b.LocationIndicatorActive || a.UserLabel != "" || a.LocationIndicatorActive {
		t.Fatal("unexpected loop labels or indicator states in the collection")
	}
	if b.CoolingLoopType != "TCS" || a.CoolingLoopType != "RowTCS" ||
		!slices.Equal(b.SupplyEquipmentNames, []string{"Demo CDU 2", "", "", "Demo CDU 1"}) ||
		!slices.Equal(b.ConsumingEquipmentNames, []string{"Demo chassis B", "Demo chassis A"}) ||
		b.CoolantLevelPercent.Reading == nil || *b.CoolantLevelPercent.Reading != 89.5 ||
		b.CoolantLevelPercent.DataSourceURI != source || b.CoolantLevelStatus != "OK" || b.CoolantQuality != "Warning" ||
		b.RatedFlowLitersPerMinute == nil || *b.RatedFlowLitersPerMinute != 12.5 ||
		b.RatedPressurekPa == nil || *b.RatedPressurekPa != 100 || b.Status.Health != "OK" ||
		a.RatedFlowLitersPerMinute == nil || *a.RatedFlowLitersPerMinute != 0 ||
		a.CoolantLevelPercent.Reading != nil || a.RatedPressurekPa != nil || a.Status.Health != "Warning" {
		t.Fatalf("unexpected reported cooling loop values: %+v %+v", b, a)
	}
	direct, err := schemas.GetCoolingLoop(f, last)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{schemas.DefaultServiceRoot, equipment, loops, next, first, missing, last, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
