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

func TestDeclaredStorageSystemCatalogAndRoles(t *testing.T) {
	const catalog = "/redfish/v1/StorageSystems/catalog"
	const cursor = catalog + "?cursor=next"
	const first = catalog + "/B"
	const missing = catalog + "/unavailable"
	const second = catalog + "/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"StorageSystems":{"@odata.id":%q},
			"Systems":{"@odata.id":"/redfish/v1/Systems/ignored"},"StorageServices":{"@odata.id":"/redfish/v1/StorageServices/ignored"}}`, catalog)),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],
			"Members@odata.nextLink":%q}`, first, missing, cursor)),
		cursor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, second)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","Model":"Demo storage host",
			"HostingRoles":["StorageServer","VendorStorage"],"Status":{"Health":"OK"},"Storage":{"@odata.id":%q}}`, first, first+"/child-storage")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic storage host unavailable"}}`),
		second:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"A","HostingRoles":null,"Status":{"Health":"Warning"}}`, second)),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot}) {
		t.Fatalf("unexpected root or automatic request: %+v %v %v", root, err, f.calls)
	}
	items, err := root.StorageSystems()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[0].Model != "Demo storage host" ||
		!slices.Equal(items[0].HostingRoles, []schemas.HostingRole{"StorageServer", "VendorStorage"}) ||
		items[1].ODataID != second || len(items[1].HostingRoles) != 0 || items[1].Status.Health != "Warning" {
		t.Fatalf("unexpected catalog order, status, roles or 404: %+v %v", items, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{catalog, cursor, first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected ordinary systems, services or nested storage GET: %v", f.calls)
	}
}

func TestStorageSystemsCatalogDoesNotFallback(t *testing.T) {
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, `{
			"Links":{"StorageSystems":{"@odata.id":"/redfish/v1/StorageSystems/catalog"}},
			"Systems":{"@odata.id":"/redfish/v1/Systems"},"StorageServices":{"@odata.id":"/redfish/v1/StorageServices"}
		}`),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	items, err := root.StorageSystems()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot}) {
		t.Fatalf("unexpected fallback or extra request: %+v %v %v", items, err, f.calls)
	}
}
