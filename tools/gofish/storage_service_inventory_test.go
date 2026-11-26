package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceRootSwordfishStorageMetadata(t *testing.T) {
	const catalog = "/redfish/v1/StorageServices/catalog"
	const next = catalog + "?$skiptoken=second"
	const b, missing, a = catalog + "/B", catalog + "/unavailable", catalog + "/A"
	aBody := `{"Id":"A","StoragePools":null,"Status":{"Health":"VendorHealth"}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"StorageServices":{"@odata.id":%q},"Storage":{"@odata.id":"/redfish/v1/Storage"},"Systems":{"@odata.id":"/redfish/v1/Systems"}}`, catalog)),
		catalog:                    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, missing, next)),
		next:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","Status":{"Health":"OK","HealthRollup":"Warning"},
			"Drives":{"@odata.id":%q},"StoragePools":{"@odata.id":%q},"Volumes":{"@odata.id":%q},
			"Endpoints":{"@odata.id":%q},"DefaultClassOfService":{"@odata.id":%q},"Metrics":{"@odata.id":%q}
		}`, b+"/Media", b+"/Pools", b+"/Exports", b+"/Endpoints", b+"/Policy", b+"/Metrics")),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		a:       driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	items, err := root.StorageServices()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" || items[0].Status.Health != "OK" ||
		items[0].Status.HealthRollup != "Warning" || items[1].Status.Health != "VendorHealth" {
		t.Fatalf("unexpected storage service summary, ordering or failed URI: %+v %v", items, err)
	}
	direct, err := schemas.GetStorageService(f, a)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("unexpected direct service metadata: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{schemas.DefaultServiceRoot, catalog, next, b, missing, a, a}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected storage device, pool, volume or provisioning request: %v", f.calls)
	}
}

func TestSavedStorageServiceReportedCounts(t *testing.T) {
	maxInt := int(^uint(0) >> 1)
	for _, tc := range []struct {
		body string
		want [4]int
	}{
		{fmt.Sprintf(`{"LinesOfService":[],"LinesOfService@odata.count":%d,"StorageSubsystems":[{"@odata.id":"/redfish/v1/Storage/A"}],"StorageSubsystems@odata.count":8,"SpareResourceSets":[],"SpareResourceSets@odata.count":7,"Redundancy@odata.count":2}`, maxInt), [4]int{maxInt, 8, 7, 2}},
		{`{"LinesOfService@odata.count":0,"StorageSubsystems@odata.count":null,"SpareResourceSets@odata.count":null,"Redundancy@odata.count":0}`, [4]int{}},
		{`{"StorageSubsystems":[{"@odata.id":"/redfish/v1/Storage/A"}],"SpareResourceSets":[],"Links":{"LinesOfService@odata.count":1,"StorageSubsystems@odata.count":2,"SpareResourceSets@odata.count":3,"Redundancy@odata.count":4},"Status":{"Health":"Warning"}}`, [4]int{}},
	} {
		var service schemas.StorageService
		if err := json.Unmarshal([]byte(tc.body), &service); err != nil {
			t.Fatal(err)
		}
		got := [4]int{service.LinesOfServiceCount, service.StorageSubsystemsCount, service.SpareResourceSetsCount, service.RedundancyCount}
		if got != tc.want {
			t.Errorf("reported service counts: got %v, want %v", got, tc.want)
		}
	}
}

func TestSavedStorageServiceIdentifierAndLineCollections(t *testing.T) {
	const a = "/redfish/v1/StorageServices/demo/LinesOfService/A"
	const b = "/redfish/v1/StorageServices/demo/LinesOfService/B"
	for _, tc := range []struct {
		body         string
		name, format string
		uris         []string
		count        int
	}{
		{fmt.Sprintf(`{"Identifier":{"DurableName":"0007-Ab","DurableNameFormat":"FutureFormat"},"LinesOfService":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],"LinesOfService@odata.count":11}`, b, a, b), "0007-Ab", "FutureFormat", []string{b, a, b}, 11},
		{`{"Identifier":{},"LinesOfService":[]}`, "", "", []string{}, 0},
		{`{"Identifier":null,"LinesOfService":null}`, "", "", nil, 0},
		{`{"Id":"other","Identifiers":[{"DurableName":"other"}],"LinesOfService@odata.count":5}`, "", "", nil, 5},
	} {
		var service schemas.StorageService
		if err := json.Unmarshal([]byte(tc.body), &service); err != nil {
			t.Fatal(err)
		}
		id := service.Identifier
		if id.DurableName != tc.name || string(id.DurableNameFormat) != tc.format || service.LinesOfServiceCount != tc.count {
			t.Fatalf("unexpected service identity or count in %s", tc.body)
		}
		if (service.LinesOfService == nil) != (tc.uris == nil) || len(service.LinesOfService) != len(tc.uris) {
			t.Fatalf("unexpected link presence or length in %s", tc.body)
		}
		for i, line := range service.LinesOfService {
			if line.ODataID != tc.uris[i] {
				t.Errorf("link %d: got %q, want %q", i, line.ODataID, tc.uris[i])
			}
		}
	}
}
