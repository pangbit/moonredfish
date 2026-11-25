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

func TestDeclaredManagerCatalogWithPartialMembers(t *testing.T) {
	const catalog = "/redfish/v1/Managers/catalog"
	const cursor = catalog + "?cursor=next"
	const first = catalog + "/B"
	const missing = catalog + "/unavailable"
	const second = catalog + "/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Managers":{"@odata.id":%q},
			"Links":{"ManagerProvidingService":{"@odata.id":"/redfish/v1/Managers/unrequested-provider"}}}`, catalog)),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],
			"Members@odata.nextLink":%q}`, first, missing, cursor)),
		cursor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, second)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","ManagerType":"BMC",
			"FirmwareVersion":"01.12","Status":{"Health":"OK","HealthRollup":"Warning"},
			"ManagerDiagnosticData":{"@odata.id":%q}}`, first, first+"/unrequested-diagnostics")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic manager unavailable"}}`),
		second: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"A","ManagerType":"VendorManager",
			"FirmwareVersion":null,"Links":{"ManagedBy":[{"@odata.id":%q}]}}`, second, first)),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	items, err := root.Managers()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[0].ManagerType != "BMC" ||
		items[0].FirmwareVersion != "01.12" || items[0].Status.HealthRollup != "Warning" ||
		items[1].ODataID != second || items[1].ManagerType != "VendorManager" || items[1].FirmwareVersion != "" {
		t.Fatalf("unexpected manager order, fields or 404: %+v %v", items, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{catalog, cursor, first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if f.calls[0] != schemas.DefaultServiceRoot || !slices.Equal(got, want) {
		t.Fatalf("unexpected provider, diagnostic, or second root GET: %v", f.calls)
	}
}

func TestManagerCatalogDoesNotUseProvidingManager(t *testing.T) {
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, `{"Links":{
			"Managers":{"@odata.id":"/redfish/v1/Managers/catalog"},
			"ManagerProvidingService":{"@odata.id":"/redfish/v1/Managers/provider"}
		}}`),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	items, err := root.Managers()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot}) {
		t.Fatalf("unexpected provider fallback or request: %+v %v %v", items, err, f.calls)
	}
}
