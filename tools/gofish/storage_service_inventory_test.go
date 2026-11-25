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
