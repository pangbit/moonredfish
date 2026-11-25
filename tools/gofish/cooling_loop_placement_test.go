package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCoolingLoopConnectivityAndPhysicalPlacement(t *testing.T) {
	const connected = "/redfish/v1/Chassis/rack"
	const enclosing = "/redfish/v1/Chassis/coolant-bay"
	const site = "/redfish/v1/Facilities/catalog/B"
	const first = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
	const missing = "/redfish/v1/ThermalEquipment/CoolingLoops/unavailable"
	const second = "/redfish/v1/ThermalEquipment/CoolingLoops/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		connected: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"ConnectedCoolingLoops":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"CoolingUnits":[{"@odata.id":"/redfish/v1/ThermalEquipment/CDUs/ignored"}]}
		}`, first, missing, second)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","CoolantLevelPercent":{"Reading":0},
			"PrimaryCoolantConnectors":{"@odata.id":%q},"Links":{"Chassis":{"@odata.id":%q},"Facility":{"@odata.id":%q}}}
		`, first, first+"/Supply", enclosing, site)),
		missing:   driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic loop unavailable"}}`),
		second:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1","Links":{"Chassis":null}}`, second)),
		enclosing: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"coolant-bay","ChassisType":"Enclosure"}`, enclosing)),
		site: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","FacilityType":"Building",
			"Links":{"CoolingLoops":[{"@odata.id":%q}]}}`, site, first)),
	}}
	chassis, err := schemas.GetChassis(f, connected)
	if err != nil || !slices.Equal(f.calls, []string{connected}) {
		t.Fatalf("unexpected chassis or implicit topology requests: %+v %v %v", chassis, err, f.calls)
	}
	loops, err := chassis.ConnectedCoolingLoops()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(loops) != 2 || loops[0].ODataID != first || loops[0].CoolantLevelPercent.Reading == nil ||
		*loops[0].CoolantLevelPercent.Reading != 0 || loops[1].ODataID != second {
		t.Fatalf("unexpected linked loops or partial error: %+v %v", loops, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("connected-loop read reached another scope: %v", f.calls)
	}
	a, errA := loops[1].Chassis()
	b, errB := loops[1].Facility()
	if errA != nil || errB != nil || a != nil || b != nil || len(f.calls) != 4 {
		t.Fatalf("unexpected inferred containers: %+v %v %+v %v %v", a, errA, b, errB, f.calls)
	}
	physical, err := loops[0].Chassis()
	if err != nil || physical == nil || physical.ODataID != enclosing || physical.ChassisType != "Enclosure" {
		t.Fatalf("unexpected physical container: %+v %v", physical, err)
	}
	place, err := loops[0].Facility()
	if err != nil || place == nil || place.ODataID != site || place.FacilityType != "Building" ||
		!slices.Equal(f.calls[4:], []string{enclosing, site}) {
		t.Fatalf("unexpected facility or nested reads: %+v %v %v", place, err, f.calls)
	}
}

func TestCoolingLoopPlacementDoesNotFallback(t *testing.T) {
	const chassis = "/redfish/v1/Chassis/rack"
	const loop = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		chassis: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ConnectedCoolingLoops":[{"@odata.id":%q}],
			"Links":{"ConnectedCoolingLoops":null}}`, loop)),
		loop: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Chassis":{"@odata.id":%q},"Links":{"Facility":null}}`, chassis)),
	}}
	owner, err := schemas.GetChassis(f, chassis)
	if err != nil {
		t.Fatal(err)
	}
	item, err := schemas.GetCoolingLoop(f, loop)
	if err != nil {
		t.Fatal(err)
	}
	loops, loopErr := owner.ConnectedCoolingLoops()
	c, cErr := item.Chassis()
	place, placeErr := item.Facility()
	if loopErr != nil || len(loops) != 0 || cErr != nil || c != nil || placeErr != nil || place != nil ||
		!slices.Equal(f.calls, []string{chassis, loop}) {
		t.Fatalf("unexpected fallback or request: %+v %v %+v %v %+v %v %v", loops, loopErr, c, cErr, place, placeErr, f.calls)
	}
}
