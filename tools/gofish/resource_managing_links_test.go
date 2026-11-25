package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSystemAndChassisDeclareManagingPeers(t *testing.T) {
	const node = "/redfish/v1/Systems/node"
	const rack = "/redfish/v1/Chassis/rack"
	const primary = "/redfish/v1/Managers/system"
	const shared = "/redfish/v1/Managers/shared"
	const unavailable = "/redfish/v1/Managers/unavailable"
	sharedBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"shared","ManagerType":"EnclosureManager"}`, shared)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		node: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Links":{"ManagedBy":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}
		}`, primary, unavailable, shared)),
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Links":{"ManagedBy":[{"@odata.id":%q}],"ManagersInChassis":[{"@odata.id":"/redfish/v1/Managers/local"}]}
		}`, shared)),
		primary: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"system","ManagerType":"BMC","ManagerDiagnosticData":{"@odata.id":%q},
			"Links":{"ManagerForServers":[{"@odata.id":%q}]}
		}`, primary, primary+"/DiagnosticData", node)),
		shared:      driveVolumeReply(http.StatusOK, sharedBody, sharedBody),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic manager unavailable"}}`),
	}}
	system, err := schemas.GetComputerSystem(f, node)
	if err != nil {
		t.Fatal(err)
	}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil || !slices.Equal(f.calls, []string{node, rack}) {
		t.Fatalf("unexpected chassis or implicit manager GETs: %+v %v %v", chassis, err, f.calls)
	}
	a, err := system.ManagedBy()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(a) != 2 || a[0].ODataID != primary || a[0].ManagerType != "BMC" || a[1].ODataID != shared {
		t.Fatalf("unexpected system manager order or partial result: %+v %v", a, err)
	}
	actual := slices.Clone(f.calls[2:])
	expected := []string{primary, unavailable, shared}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected system manager GETs: %v", f.calls)
	}
	b, err := chassis.ManagedBy()
	if err != nil || len(b) != 1 || b[0].ODataID != shared || b[0].ManagerType != "EnclosureManager" ||
		!slices.Equal(f.calls[5:], []string{shared}) {
		t.Fatalf("unexpected independent chassis manager or GETs: %+v %v %v", b, err, f.calls)
	}
}

func TestManagingPeersDoNotUsePhysicalLocation(t *testing.T) {
	const node = "/redfish/v1/Systems/node"
	const rack = "/redfish/v1/Chassis/rack"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		node: driveVolumeReply(http.StatusOK, `{"ManagedBy":[{"@odata.id":"/redfish/v1/Managers/demo"}]}`),
		rack: driveVolumeReply(http.StatusOK, `{
			"Links":{"ManagedBy":null,"ManagersInChassis":[{"@odata.id":"/redfish/v1/Managers/demo"}]}
		}`),
	}}
	system, err := schemas.GetComputerSystem(f, node)
	if err != nil {
		t.Fatal(err)
	}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	a, aErr := system.ManagedBy()
	b, bErr := chassis.ManagedBy()
	if aErr != nil || len(a) != 0 || bErr != nil || len(b) != 0 || !slices.Equal(f.calls, []string{node, rack}) {
		t.Fatalf("unexpected inferred managers or GETs: %+v %v %+v %v %v", a, aErr, b, bErr, f.calls)
	}
}
