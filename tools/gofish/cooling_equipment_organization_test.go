package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCoolingEquipmentDeclaredFacilityAndManagers(t *testing.T) {
	const unit = "/redfish/v1/ThermalEquipment/CDUs/0"
	const loop = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
	const site = "/redfish/v1/Facilities/catalog/B"
	const supervisor = "/redfish/v1/Managers/equipment"
	const missing = "/redfish/v1/Managers/unavailable"
	const shared = "/redfish/v1/Managers/shared"
	sharedBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"shared","ManagerType":"EnclosureManager"}`, shared)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		unit: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"Facility":{"@odata.id":%q},"Chassis":[{"@odata.id":"/redfish/v1/Chassis/ignored"}],
			"ManagedBy":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}}`, site, supervisor, missing, shared)),
		loop: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"Facility":{"@odata.id":%q},"ManagedBy":[{"@odata.id":%q}]}}`, site, shared)),
		site: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","FacilityType":"Building",
			"Links":{"ManagedBy":[{"@odata.id":"/redfish/v1/Managers/facility"}]}}`, site)),
		supervisor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"equipment",
			"ManagerType":"ManagementController","ManagerDiagnosticData":{"@odata.id":%q}}`, supervisor, supervisor+"/Diagnostics")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic manager unavailable"}}`),
		shared:  driveVolumeReply(http.StatusOK, sharedBody, sharedBody),
	}}
	owner, err := schemas.GetCoolingUnit(f, unit)
	if err != nil {
		t.Fatal(err)
	}
	loopInfo, err := schemas.GetCoolingLoop(f, loop)
	if err != nil || !slices.Equal(f.calls, []string{unit, loop}) {
		t.Fatalf("unexpected owner, loop, or implicit request: %+v %v %v", loopInfo, err, f.calls)
	}
	place, err := owner.Facility()
	if err != nil || place == nil || place.ODataID != site || place.FacilityType != "Building" ||
		!slices.Equal(f.calls, []string{unit, loop, site}) {
		t.Fatalf("unexpected facility or nested requests: %+v %v %v", place, err, f.calls)
	}
	a, err := owner.ManagedBy()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(a) != 2 || a[0].ODataID != supervisor || a[1].ODataID != shared {
		t.Fatalf("unexpected unit manager order or partial failure: %+v %v", a, err)
	}
	got := slices.Clone(f.calls[3:])
	want := []string{supervisor, missing, shared}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected inherited manager or diagnostics request: %v", f.calls)
	}
	b, err := loopInfo.ManagedBy()
	if err != nil || len(b) != 1 || b[0].ODataID != shared || b[0].ManagerType != "EnclosureManager" ||
		!slices.Equal(f.calls[6:], []string{shared}) {
		t.Fatalf("unexpected loop managers or nested requests: %+v %v %v", b, err, f.calls)
	}
}

func TestCoolingEquipmentOrganizationDoesNotInfer(t *testing.T) {
	const unit = "/redfish/v1/ThermalEquipment/CDUs/0"
	const loop = "/redfish/v1/ThermalEquipment/CoolingLoops/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		unit: driveVolumeReply(http.StatusOK, `{"Facility":{"@odata.id":"/redfish/v1/Facilities/catalog/B"},
			"Links":{"Chassis":[{"@odata.id":"/redfish/v1/Chassis/rack"}],"ManagedBy":null}}`),
		loop: driveVolumeReply(http.StatusOK, `{"Links":{"Facility":{"@odata.id":"/redfish/v1/Facilities/catalog/B"}},
			"CoolingManagerURI":"https://cooling-manager.example.invalid"}`),
	}}
	owner, err := schemas.GetCoolingUnit(f, unit)
	if err != nil {
		t.Fatal(err)
	}
	loopInfo, err := schemas.GetCoolingLoop(f, loop)
	if err != nil {
		t.Fatal(err)
	}
	place, placeErr := owner.Facility()
	a, aErr := owner.ManagedBy()
	b, bErr := loopInfo.ManagedBy()
	if placeErr != nil || place != nil || aErr != nil || len(a) != 0 || bErr != nil || len(b) != 0 ||
		!slices.Equal(f.calls, []string{unit, loop}) {
		t.Fatalf("unexpected inferred peer or read: %+v %v %+v %v %+v %v %v", place, placeErr, a, aErr, b, bErr, f.calls)
	}
}
