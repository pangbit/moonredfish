package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestManagerSeparateManagedAndManagingPeers(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const child = "/redfish/v1/Managers/child"
	const absent = "/redfish/v1/Managers/unavailable"
	const another = "/redfish/v1/Managers/another"
	const supervisor = "/redfish/v1/Managers/supervisor"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"ManagerForManagers":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"ManagedBy":[{"@odata.id":%q}],"ManagerForServers":[{"@odata.id":"/redfish/v1/Systems/unrequested"}]}
		}`, child, absent, another, supervisor)),
		child: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"child","ManagerType":"BMC",
			"Links":{"ManagedBy":[{"@odata.id":%q}]},"ManagerDiagnosticData":{"@odata.id":%q}}`, child, manager, child+"/Diagnostics")),
		absent:  driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic manager unavailable"}}`),
		another: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"another"}`, another)),
		supervisor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"supervisor","Status":{"Health":"Warning"},
			"Links":{"ManagerForManagers":[{"@odata.id":%q}]}}`, supervisor, manager)),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil || !slices.Equal(f.calls, []string{manager}) {
		t.Fatalf("unexpected owner or implicit manager navigation: %+v %v %v", owner, err, f.calls)
	}
	items, err := owner.ManagerForManagers()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != child || items[0].ManagerType != "BMC" || items[1].ODataID != another {
		t.Fatalf("unexpected managed peer order or 404: %+v %v", items, err)
	}
	inferred, err := items[1].ManagedBy()
	got := slices.Clone(f.calls[1:])
	want := []string{child, absent, another}
	slices.Sort(got)
	slices.Sort(want)
	if err != nil || len(inferred) != 0 || !slices.Equal(got, want) {
		t.Fatalf("unexpected inferred, recursive or diagnostic request: %+v %v %v", inferred, err, f.calls)
	}
	leaders, err := owner.ManagedBy()
	if err != nil || len(leaders) != 1 || leaders[0].ODataID != supervisor || leaders[0].Status.Health != "Warning" ||
		!slices.Equal(f.calls[4:], []string{supervisor}) {
		t.Fatalf("unexpected managing peer or nested request: %+v %v %v", leaders, err, f.calls)
	}
}

func TestManagerPeersDoNotFallbackToOtherRoles(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, `{
			"ManagerForManagers":[{"@odata.id":"/redfish/v1/Managers/other"}],
			"Links":{"ManagedBy":null,"ManagerForServers":[{"@odata.id":"/redfish/v1/Systems/node"}]}
		}`),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil {
		t.Fatal(err)
	}
	a, aErr := owner.ManagerForManagers()
	b, bErr := owner.ManagedBy()
	if aErr != nil || len(a) != 0 || bErr != nil || len(b) != 0 || !slices.Equal(f.calls, []string{manager}) {
		t.Fatalf("unexpected inferred peer or request: %+v %v %+v %v %v", a, aErr, b, bErr, f.calls)
	}
}
