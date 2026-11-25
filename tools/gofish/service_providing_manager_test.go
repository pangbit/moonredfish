package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceRootDeclaredProvidingManager(t *testing.T) {
	const catalog = "/redfish/v1/Managers"
	const provider = "/redfish/v1/Managers/providers/current"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Managers":{"@odata.id":%q},
			"Links":{"ManagerProvidingService":{"@odata.id":%q},"Sessions":{"@odata.id":"/redfish/v1/SessionService/Sessions"}}}`, catalog, provider)),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, catalog+"/first")),
		provider: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"current",
			"ManagerType":"BMC","FirmwareVersion":"01.12","Status":{"Health":"Warning"},"ManagerDiagnosticData":{"@odata.id":%q}}`,
			provider, provider+"/Diagnostics")),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot}) {
		t.Fatalf("unexpected root or implicit GET: %+v %v %v", root, err, f.calls)
	}
	owner, err := root.ManagerProvidingService()
	if err != nil || owner == nil || owner.ODataID != provider || owner.ManagerType != "BMC" ||
		owner.FirmwareVersion != "01.12" || owner.Status.Health != "Warning" ||
		!slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, provider}) {
		t.Fatalf("unexpected provider or catalog, diagnostics or session request: %+v %v %v", owner, err, f.calls)
	}
}

func TestServiceProviderIsNotInferredAndKeeps404(t *testing.T) {
	const unavailable = "/redfish/v1/Managers/unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK,
			`{"ManagerProvidingService":{"@odata.id":"/redfish/v1/Managers/top-only"},"Managers":{"@odata.id":"/redfish/v1/Managers"}}`,
			fmt.Sprintf(`{"Links":{"ManagerProvidingService":{"@odata.id":%q}}}`, unavailable)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic service provider unavailable"}}`),
	}}
	absent, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	owner, err := absent.ManagerProvidingService()
	if err != nil || owner != nil || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot}) {
		t.Fatalf("unexpected inferred provider or request: %+v %v %v", owner, err, f.calls)
	}
	declared, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	owner, err = declared.ManagerProvidingService()
	if owner != nil || status(err) != http.StatusNotFound ||
		!slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, schemas.DefaultServiceRoot, unavailable}) {
		t.Fatalf("declared provider failure was hidden or extra reads occurred: %+v %v %v", owner, err, f.calls)
	}
}
