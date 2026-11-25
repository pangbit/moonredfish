package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageServiceTopLevelSpareSets(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const first = service + "/SpareSets/B"
	const missing = service + "/SpareSets/unavailable"
	const second = service + "/SpareSets/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		service: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"SpareResourceSets":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"StoragePools":{"@odata.id":%q},"Links":{"SpareResourceSets":[{"@odata.id":%q}]}
		}`, first, missing, second, service+"/unrequested-pools", service+"/SpareSets/ignored")),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","ResourceType":"Drive",
			"OnLine":true,"TimeToProvision":"PT00H02M","Links":{"ReplacementSpareSets":[{"@odata.id":%q}]}
		}`, first, service+"/Replacement/unrequested")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic service spare set unavailable"}}`),
		second:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"A","OnLine":false,"TimeToProvision":null}`, second)),
	}}
	owner, err := schemas.GetStorageService(f, service)
	if err != nil || !slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected service or implicit request: %+v %v %v", owner, err, f.calls)
	}
	items, err := owner.SpareResourceSets()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || !items[0].OnLine || items[0].TimeToProvision != "PT00H02M" ||
		items[1].ODataID != second || items[1].OnLine || items[1].TimeToProvision != "" {
		t.Fatalf("unexpected sets, order or failure: %+v %v", items, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected pool, replacement, or other request: %v", f.calls)
	}
}

func TestStorageServiceSpareSetsDoNotFallBack(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const catalog = service + "/supplied-spare-sets"
	const uri = catalog + "/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		service: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"SpareResourceSets":[{"@odata.id":%q}]},
			"StoragePools":{"@odata.id":%q}}`, uri, service+"/unrequested-pools")),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, uri)),
		uri:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","ResourceType":"VendorSpare"}`, uri)),
	}}
	owner, err := schemas.GetStorageService(f, service)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.SpareResourceSets()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected service spare-set guess: %+v %v %v", items, err, f.calls)
	}
	supplied, err := schemas.ListReferencedSpareResourceSets(f, catalog)
	if err != nil || len(supplied) != 1 || supplied[0].ODataID != uri || supplied[0].ResourceType != "VendorSpare" ||
		!slices.Equal(f.calls, []string{service, catalog, uri}) {
		t.Fatalf("unexpected supplied collection result: %+v %v %v", supplied, err, f.calls)
	}
}
