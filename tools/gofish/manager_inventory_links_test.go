package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestManagerDeclaredInventoryAssociations(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const a = "/redfish/v1/Systems/0"
	const unavailable = "/redfish/v1/Systems/unavailable"
	const b = "/redfish/v1/Systems/1"
	const rack = "/redfish/v1/Chassis/0"
	const shared = "/redfish/v1/Chassis/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"ManagerForServers":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"ManagerForChassis":[{"@odata.id":%q},{"@odata.id":%q}],
			"ManagerInChassis":{"@odata.id":"/redfish/v1/Chassis/location"}
		}}`, a, unavailable, b, rack, shared)),
		a: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Status":{"Health":"OK"},
			"Links":{"Chassis":[{"@odata.id":"/redfish/v1/Chassis/unrequested"}]}}`, a)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic system unavailable"}}`),
		b:           driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1","Status":{"Health":"Warning"}}`, b)),
		rack:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Status":{"Health":"Critical"}}`, rack)),
		shared:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"2","Status":{"Health":"OK"}}`, shared)),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil || owner == nil || !slices.Equal(f.calls, []string{manager}) {
		t.Fatalf("unexpected owner or implicit inventory requests: %+v %v %v", owner, err, f.calls)
	}
	systems, err := owner.ManagerForServers()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(systems) != 2 || systems[0].ODataID != a || systems[0].Status.Health != "OK" ||
		systems[1].ODataID != b || systems[1].Status.Health != "Warning" {
		t.Fatalf("unexpected ordered systems or partial errors: %+v %v", systems, err)
	}
	actual := slices.Clone(f.calls[1:])
	expected := []string{a, unavailable, b}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("system read unexpectedly followed a different link: %v", f.calls)
	}
	chassis, err := owner.ManagerForChassis()
	if err != nil || len(chassis) != 2 || chassis[0].ODataID != rack ||
		chassis[0].ID != systems[0].ID || chassis[0].Status.Health != "Critical" || chassis[1].ODataID != shared {
		t.Fatalf("unexpected independent chassis identities: %+v %v", chassis, err)
	}
	actual = slices.Clone(f.calls[4:])
	slices.Sort(actual)
	if !slices.Equal(actual, []string{rack, shared}) {
		t.Fatalf("chassis read unexpectedly followed a different link: %v", f.calls)
	}
}

func TestManagerNoInferredInventoryAssociations(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, `{
			"ManagerForServers":[{"@odata.id":"/redfish/v1/Systems/0"}],
			"Links":{"ManagerForChassis":null,"ManagerInChassis":{"@odata.id":"/redfish/v1/Chassis/location"}}
		}`),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil {
		t.Fatal(err)
	}
	systems, systemErr := owner.ManagerForServers()
	chassis, chassisErr := owner.ManagerForChassis()
	if systemErr != nil || len(systems) != 0 || chassisErr != nil || len(chassis) != 0 ||
		!slices.Equal(f.calls, []string{manager}) {
		t.Fatalf("unexpected inferred association: %+v %v %+v %v %v", systems, systemErr, chassis, chassisErr, f.calls)
	}
}
