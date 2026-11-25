package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStoragePoolDeclaredSpareResourceSets(t *testing.T) {
	const pool = "/redfish/v1/StorageServices/site/Pools/0"
	const first = "/redfish/v1/StorageServices/site/SpareSets/B"
	const missing = "/redfish/v1/StorageServices/site/SpareSets/unavailable"
	const second = "/redfish/v1/StorageServices/site/SpareSets/A"
	secondBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"A","OnLine":null,"ResourceType":"VendorSpare","TimeToProvision":null}`, second)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		pool: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"SpareResourceSets":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"DedicatedSpareDrives":[{"@odata.id":"/redfish/v1/Chassis/rack/Drives/unrequested"}]}
		}`, first, missing, second)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","OnLine":false,"ResourceType":"Drive",
			"TimeToProvision":"PT0S","TimeToReplenish":"PT2H","OnHandLocation":{"Info":"Fixture-only storage detail"},
			"Links":{"OnHandSpares":[{"@odata.id":"/redfish/v1/Chassis/rack/Drives/not-requested"}],
				"ReplacementSpareSets":[{"@odata.id":"/redfish/v1/StorageServices/site/SpareSets/ignored"}]}
		}`, first)),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic spare set unavailable"}}`),
		second:  driveVolumeReply(http.StatusOK, secondBody, secondBody),
	}}
	owner, err := schemas.GetStoragePool(f, pool)
	if err != nil || !slices.Equal(f.calls, []string{pool}) {
		t.Fatalf("unexpected pool or implicit spare requests: %+v %v %v", owner, err, f.calls)
	}
	sets, err := owner.SpareResourceSets()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(sets) != 2 || sets[0].ODataID != first || sets[0].OnLine || sets[0].ResourceType != "Drive" ||
		sets[0].TimeToProvision != "PT0S" || sets[0].TimeToReplenish != "PT2H" || sets[1].ODataID != second ||
		sets[1].OnLine || sets[1].ResourceType != "VendorSpare" || sets[1].TimeToProvision != "" || sets[1].TimeToReplenish != "" {
		t.Fatalf("unexpected spare set order, reported durations or 404: %+v %v", sets, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected member, dedicated-spare or replacement reads: %v", f.calls)
	}
	direct, err := schemas.GetSpareResourceSet(f, second)
	if err != nil || direct == nil || direct.ODataID != second || !slices.Equal(f.calls[4:], []string{second}) {
		t.Fatalf("unexpected direct spare-set read: %+v %v %v", direct, err, f.calls)
	}
}

func TestStoragePoolSpareSetLinksDoNotFallback(t *testing.T) {
	const pool = "/redfish/v1/StorageServices/site/Pools/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		pool: driveVolumeReply(http.StatusOK, `{
			"SpareResourceSets":[{"@odata.id":"/redfish/v1/StorageServices/site/SpareSets/ignored"}],
			"Links":{"SpareResourceSets":null,"DedicatedSpareDrives":[{"@odata.id":"/redfish/v1/Chassis/rack/Drives/not-requested"}]}
		}`),
	}}
	owner, err := schemas.GetStoragePool(f, pool)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.SpareResourceSets()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{pool}) {
		t.Fatalf("unexpected inferred spare set or request: %+v %v %v", items, err, f.calls)
	}
}
