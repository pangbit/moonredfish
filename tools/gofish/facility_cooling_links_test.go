package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFacilityDeclaredCoolingRoles(t *testing.T) {
	const site = "/redfish/v1/Facilities/site"
	const first = "/redfish/v1/ThermalEquipment/CDUs/0"
	const unavailable = "/redfish/v1/ThermalEquipment/CDUs/unavailable"
	const second = "/redfish/v1/ThermalEquipment/CDUs/1"
	const loop = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
	const immersion = "/redfish/v1/ThermalEquipment/ImmersionUnits/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		site: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"CDUs":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"CoolingLoops":[{"@odata.id":%q}],"ImmersionUnits":[{"@odata.id":%q}],
			"ContainsFacilities":[{"@odata.id":"/redfish/v1/Facilities/other"}]}
		}`, first, unavailable, second, loop, immersion)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":"CDU",
			"Pumps":{"@odata.id":%q},"Status":{"Health":"OK"}}`, first, first+"/Pumps")),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic CDU unavailable"}}`),
		second:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1"}`, second)),
		loop:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","CoolantType":"Water","CoolantLevelPercent":{"Reading":0}}`, loop)),
		immersion: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":"ImmersionUnit",
			"Status":{"Health":"Warning"}}`, immersion)),
	}}
	owner, err := schemas.GetFacility(f, site)
	if err != nil || !slices.Equal(f.calls, []string{site}) {
		t.Fatalf("unexpected owner or implicit cooling request: %+v %v %v", owner, err, f.calls)
	}
	cdus, err := owner.CDUs()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(cdus) != 2 || cdus[0].ODataID != first || cdus[0].EquipmentType != "CDU" ||
		cdus[1].ODataID != second || cdus[1].EquipmentType != "" {
		t.Fatalf("unexpected CDU order, observed type or 404: %+v %v", cdus, err)
	}
	actual := slices.Clone(f.calls[1:])
	expected := []string{first, unavailable, second}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected nested cooling request: %v", f.calls)
	}
	loops, err := owner.CoolingLoops()
	if err != nil || len(loops) != 1 || loops[0].ODataID != loop ||
		loops[0].CoolantLevelPercent.Reading == nil || *loops[0].CoolantLevelPercent.Reading != 0 {
		t.Fatalf("unexpected cooling loop observation: %+v %v", loops, err)
	}
	tanks, err := owner.ImmersionUnits()
	if err != nil || len(tanks) != 1 || tanks[0].ODataID != immersion || tanks[0].ID != cdus[0].ID ||
		tanks[0].Status.Health != "Warning" || !slices.Equal(f.calls[4:], []string{loop, immersion}) {
		t.Fatalf("unexpected immersion identity or extra GET: %+v %v %v", tanks, err, f.calls)
	}
}

func TestFacilityNoFallbackCoolingRoles(t *testing.T) {
	const site = "/redfish/v1/Facilities/site"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		site: driveVolumeReply(http.StatusOK, `{
			"CDUs":[{"@odata.id":"/redfish/v1/ThermalEquipment/CDUs/0"}],
			"Links":{"CoolingLoops":null,"ImmersionUnits":[],"ContainsFacilities":[{"@odata.id":"/redfish/v1/Facilities/other"}]}
		}`),
	}}
	owner, err := schemas.GetFacility(f, site)
	if err != nil {
		t.Fatal(err)
	}
	cdus, cduErr := owner.CDUs()
	loops, loopErr := owner.CoolingLoops()
	tanks, tankErr := owner.ImmersionUnits()
	if cduErr != nil || len(cdus) != 0 || loopErr != nil || len(loops) != 0 || tankErr != nil ||
		len(tanks) != 0 || !slices.Equal(f.calls, []string{site}) {
		t.Fatalf("unexpected guessed role, nested placement or GET: %v %v %v %v", cduErr, loopErr, tankErr, f.calls)
	}
}
