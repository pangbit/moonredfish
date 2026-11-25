package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFacilityAndPowerDomainDeclareManagingPeers(t *testing.T) {
	const facility = "/redfish/v1/Facilities/site"
	const domain = facility + "/Power/Inventory/B"
	const facilitiesManager = "/redfish/v1/Managers/facilities"
	const shared = "/redfish/v1/Managers/shared"
	const unavailable = "/redfish/v1/Managers/unavailable"
	sharedBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"shared","ManagerType":"EnclosureManager"}`, shared)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		facility: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PowerDomains":{"@odata.id":%q},"Links":{
			"ManagedBy":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"ContainsChassis":[{"@odata.id":"/redfish/v1/Chassis/rack"}]}}`,
			facility+"/Power/Inventory", facilitiesManager, unavailable, shared)),
		domain: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"ManagedBy":[{"@odata.id":%q}],
			"RackPDUs":[{"@odata.id":"/redfish/v1/PowerEquipment/Rack/0"}]}}`, shared)),
		facilitiesManager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"facilities",
			"ManagerType":"ManagementController","ManagerDiagnosticData":{"@odata.id":%q}}`,
			facilitiesManager, facilitiesManager+"/DiagnosticData")),
		shared:      driveVolumeReply(http.StatusOK, sharedBody, sharedBody),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic manager unavailable"}}`),
	}}
	site, err := schemas.GetFacility(f, facility)
	if err != nil {
		t.Fatal(err)
	}
	area, err := schemas.GetPowerDomain(f, domain)
	if err != nil || !slices.Equal(f.calls, []string{facility, domain}) {
		t.Fatalf("unexpected implicitly requested managers: %+v %v %v", area, err, f.calls)
	}
	fromSite, err := site.ManagedBy()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(fromSite) != 2 || fromSite[0].ODataID != facilitiesManager || fromSite[0].ManagerType != "ManagementController" ||
		fromSite[1].ODataID != shared {
		t.Fatalf("unexpected site declarations or failure: %+v %v", fromSite, err)
	}
	actual := slices.Clone(f.calls[2:])
	expected := []string{facilitiesManager, unavailable, shared}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected site requests: %v", f.calls)
	}
	fromArea, err := area.ManagedBy()
	if err != nil || len(fromArea) != 1 || fromArea[0].ODataID != shared ||
		fromArea[0].ManagerType != "EnclosureManager" || !slices.Equal(f.calls[5:], []string{shared}) {
		t.Fatalf("unexpected domain declarations or added requests: %+v %v %v", fromArea, err, f.calls)
	}
}

func TestPowerDomainDoesNotInheritFacilityManagers(t *testing.T) {
	const facility = "/redfish/v1/Facilities/site"
	const domain = facility + "/Power/Inventory/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		facility: driveVolumeReply(http.StatusOK, `{"Links":{"ManagedBy":[{"@odata.id":"/redfish/v1/Managers/facilities"}]}}`),
		domain:   driveVolumeReply(http.StatusOK, `{"ManagedBy":[{"@odata.id":"/redfish/v1/Managers/facilities"}]}`),
	}}
	if _, err := schemas.GetFacility(f, facility); err != nil {
		t.Fatal(err)
	}
	owner, err := schemas.GetPowerDomain(f, domain)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.ManagedBy()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{facility, domain}) {
		t.Fatalf("unexpected inherited management or GETs: %+v %v %v", items, err, f.calls)
	}
}
