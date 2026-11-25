package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestManagerExplicitPhysicalLocation(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const second = "/redfish/v1/Managers/second"
	const unavailable = "/redfish/v1/Managers/unavailable"
	const location = "/redfish/v1/Chassis/location"
	ownerBody := fmt.Sprintf(`{
		"@odata.id":%q,"Id":"demo","ManagerType":"BMC","Links":{
			"ManagerInChassis":{"@odata.id":%q},"ManagerForChassis":[{"@odata.id":"/redfish/v1/Chassis/managed"}]}
	}`, manager, location)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager:     driveVolumeReply(http.StatusOK, ownerBody, ownerBody),
		second:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"second","ManagerType":"EnclosureManager"}`, second)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic manager unavailable"}}`),
		location: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"location","ChassisType":"Enclosure",
			"Links":{"ManagersInChassis":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"ManagedBy":[{"@odata.id":"/redfish/v1/Managers/remote"}]}}`, location, second, unavailable, manager)),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil || owner == nil || !slices.Equal(f.calls, []string{manager}) {
		t.Fatalf("unexpected owner or extra GET: %+v %v %v", owner, err, f.calls)
	}
	chassis, err := owner.ManagerInChassis()
	if err != nil || chassis == nil || chassis.ODataID != location || chassis.ChassisType != "Enclosure" ||
		!slices.Equal(f.calls, []string{manager, location}) {
		t.Fatalf("unexpected physical chassis or GETs: %+v %v %v", chassis, err, f.calls)
	}
	managers, err := chassis.ManagersInChassis()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(managers) != 2 || managers[0].ODataID != second || managers[0].ManagerType != "EnclosureManager" ||
		managers[1].ODataID != manager {
		t.Fatalf("unexpected contained manager list: %+v %v", managers, err)
	}
	reverse, err := managers[0].ManagerInChassis()
	actual := slices.Clone(f.calls[2:])
	expected := []string{second, unavailable, manager}
	slices.Sort(actual)
	slices.Sort(expected)
	if err != nil || reverse != nil || !slices.Equal(actual, expected) {
		t.Fatalf("inferred physical relationship or unwanted GET: %+v %v %v", reverse, err, f.calls)
	}
}

func TestManagerDoesNotInferPhysicalLocation(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const chassis = "/redfish/v1/Chassis/rack"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"ManagerInChassis":null,
			"ManagerForChassis":[{"@odata.id":%q}]}}`, chassis)),
		chassis: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"ManagedBy":[{"@odata.id":%q}]}}`, manager)),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil {
		t.Fatal(err)
	}
	item, err := schemas.GetChassis(f, chassis)
	if err != nil {
		t.Fatal(err)
	}
	location, locationErr := owner.ManagerInChassis()
	managers, managersErr := item.ManagersInChassis()
	if locationErr != nil || location != nil || managersErr != nil || len(managers) != 0 ||
		!slices.Equal(f.calls, []string{manager, chassis}) {
		t.Fatalf("unexpected inferred physical location: %+v %v %+v %v %v", location, locationErr, managers, managersErr, f.calls)
	}
}
