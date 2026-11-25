package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStoragePoolDeclaredClassOfServiceCatalog(t *testing.T) {
	const pool = "/redfish/v1/StorageServices/site/Pools/0"
	const catalog = pool + "/Policy/options"
	const cursor = catalog + "?cursor=next"
	const first = catalog + "/B"
	const missing = catalog + "/unavailable"
	const second = catalog + "/A"
	secondBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"A","ClassOfServiceVersion":null}`, second)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		pool: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ClassesOfService":{"@odata.id":%q},
			"AllocatedPools":{"@odata.id":%q}}`, catalog, pool+"/allocated-unrequested")),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],
			"Members@odata.nextLink":%q}`, first, missing, cursor)),
		cursor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, second)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","Name":"Demo class B",
			"ClassOfServiceVersion":"01.02.003","DataProtectionLinesOfService":[{"@odata.id":%q}],
			"DataSecurityLinesOfService":[{"@odata.id":%q}]}`, first, first+"/unrequested-protection", first+"/unrequested-security")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic class unavailable"}}`),
		second:  driveVolumeReply(http.StatusOK, secondBody, secondBody),
	}}
	owner, err := schemas.GetStoragePool(f, pool)
	if err != nil || !slices.Equal(f.calls, []string{pool}) {
		t.Fatalf("unexpected pool or implicit class GET: %+v %v %v", owner, err, f.calls)
	}
	items, err := owner.ClassesOfService()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[0].Name != "Demo class B" ||
		items[0].ClassOfServiceVersion != "01.02.003" || items[1].ODataID != second || items[1].ClassOfServiceVersion != "" {
		t.Fatalf("unexpected class order, version or 404: %+v %v", items, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{catalog, cursor, first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected protection/security detail or pool request: %v", f.calls)
	}
	direct, err := schemas.GetClassOfService(f, second)
	if err != nil || direct == nil || direct.ODataID != second || !slices.Equal(f.calls[6:], []string{second}) {
		t.Fatalf("unexpected direct class summary: %+v %v %v", direct, err, f.calls)
	}
}

func TestStoragePoolClassesDoNotFallBack(t *testing.T) {
	const pool = "/redfish/v1/StorageServices/site/Pools/0"
	const catalog = "/redfish/v1/StorageServices/site/Policy/supplied"
	const uri = catalog + "/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		pool:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"ClassesOfService":{"@odata.id":%q}}}`, catalog)),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, uri)),
		uri:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Version":"do-not-substitute"}`, uri)),
	}}
	owner, err := schemas.GetStoragePool(f, pool)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.ClassesOfService()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{pool}) {
		t.Fatalf("unexpected inferred classes or GET: %+v %v %v", items, err, f.calls)
	}
	supplied, err := schemas.ListReferencedClassOfServices(f, catalog)
	if err != nil || len(supplied) != 1 || supplied[0].ODataID != uri || supplied[0].ClassOfServiceVersion != "" ||
		!slices.Equal(f.calls, []string{pool, catalog, uri}) {
		t.Fatalf("unexpected explicitly supplied class summary: %+v %v %v", supplied, err, f.calls)
	}
}
