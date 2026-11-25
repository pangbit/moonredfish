package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageServiceSeparateDefaultAndClassCatalog(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const catalog = service + "/Policy/options"
	const cursor = catalog + "?cursor=next"
	const first = catalog + "/other"
	const missing = catalog + "/unavailable"
	const configured = catalog + "/current"
	configuredBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"current","ClassOfServiceVersion":"01.02.000"}`, configured)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		service: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ClassesOfService":{"@odata.id":%q},
			"DefaultClassOfService":{"@odata.id":%q,"Id":"current","ClassOfServiceVersion":"01.01.000"},
			"Links":{"DefaultClassOfService":{"@odata.id":%q}}}`, catalog, configured, service+"/Deprecated")),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],
			"Members@odata.nextLink":%q}`, first, missing, cursor)),
		cursor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, configured)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"other","ClassOfServiceVersion":"09.0.0",
			"DataSecurityLinesOfService":[{"@odata.id":%q}]}`, first, first+"/unrequested")),
		missing:    driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic class unavailable"}}`),
		configured: driveVolumeReply(http.StatusOK, configuredBody, configuredBody),
	}}
	owner, err := schemas.GetStorageService(f, service)
	if err != nil || !slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected service or implicit requests: %+v %v %v", owner, err, f.calls)
	}
	current, err := owner.DefaultClassOfService()
	if err != nil || current == nil || current.ODataID != configured || current.ClassOfServiceVersion != "01.01.000" ||
		!slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected expanded default or nested request: %+v %v %v", current, err, f.calls)
	}
	classes, err := owner.ClassesOfService()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(classes) != 2 || classes[0].ODataID != first || classes[0].ClassOfServiceVersion != "09.0.0" ||
		classes[1].ODataID != configured || classes[1].ClassOfServiceVersion != "01.02.000" {
		t.Fatalf("unexpected explicit catalog or 404: %+v %v", classes, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{catalog, cursor, first, missing, configured}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected policy or deprecated path read: %v", f.calls)
	}
	next, err := owner.DefaultClassOfService()
	if err != nil || next == nil || next.ODataID != configured || next.ClassOfServiceVersion != "01.02.000" ||
		!slices.Equal(f.calls[6:], []string{configured}) {
		t.Fatalf("unexpected later explicit default read: %+v %v %v", next, err, f.calls)
	}
}

func TestStorageServiceDefaultDoesNotChooseFromCatalogOrDeprecatedLink(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		service: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ClassesOfService":{"@odata.id":%q},
			"Links":{"DefaultClassOfService":{"@odata.id":%q}}}`, service+"/Policy/options", service+"/Policy/old-default")),
	}}
	owner, err := schemas.GetStorageService(f, service)
	if err != nil {
		t.Fatal(err)
	}
	item, err := owner.DefaultClassOfService()
	if err != nil || item != nil || !slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected inferred or legacy default: %+v %v %v", item, err, f.calls)
	}
}
