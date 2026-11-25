package main

import (
	"errors"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceRootStorageRetainsSubSystemsAndDeclaredVolumes(t *testing.T) {
	const catalog = "/redfish/v1/Storage/catalog"
	const cursor = catalog + "?cursor=next"
	const b, a, bad = catalog + "/B", catalog + "/A", catalog + "/unavailable"
	const volumeCatalog = b + "/Luns/current"
	const lun = volumeCatalog + "/public"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, `{"Storage":{"@odata.id":"`+catalog+`"},
			"StorageServices":{"@odata.id":"/redfish/v1/StorageServices/other"},
			"StorageSystems":{"@odata.id":"/redfish/v1/StorageSystems/other"},"Systems":{"@odata.id":"/redfish/v1/Systems/other"}}`),
		catalog: driveVolumeReply(http.StatusOK, `{"Members":[{"@odata.id":"`+b+`"},{"@odata.id":"`+bad+`"}],
			"Members@odata.nextLink":"`+cursor+`"}`),
		cursor: driveVolumeReply(http.StatusOK, `{"Members":[{"@odata.id":"`+a+`"}]}`),
		b: driveVolumeReply(http.StatusOK, `{"@odata.id":"`+b+`","Id":"B","Status":{"Health":"OK","HealthRollup":"Warning"},
			"Volumes":{"@odata.id":"`+volumeCatalog+`"}}`),
		bad:           driveVolumeReply(http.StatusNotFound, `{}`),
		a:             driveVolumeReply(http.StatusOK, `{"@odata.id":"`+a+`","Id":"A","Status":{"Health":"Warning","HealthRollup":null}}`),
		volumeCatalog: driveVolumeReply(http.StatusOK, `{"Members":[{"@odata.id":"`+lun+`"}]}`),
		lun:           driveVolumeReply(http.StatusOK, `{"@odata.id":"`+lun+`","Id":"public","RAIDType":"RAID5","CapacityBytes":3221225472}`),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	items, err := root.Storage()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[bad]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != b || items[1].ODataID != a || items[0].Status.Health != "OK" ||
		items[0].Status.HealthRollup != "Warning" || items[1].Status.Health != "Warning" ||
		items[1].Status.HealthRollup != "" {
		t.Fatalf("unexpected arrays, order or failed member: %+v %v", items, err)
	}
	got, want := slices.Clone(f.calls), []string{schemas.DefaultServiceRoot, catalog, cursor, b, bad, a}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected root storage reads: %v", f.calls)
	}
	volumes, err := items[0].Volumes()
	if err != nil || len(volumes) != 1 || volumes[0].ODataID != lun || volumes[0].RAIDType != "RAID5" ||
		volumes[0].CapacityBytes == nil || int64(*volumes[0].CapacityBytes) != 3221225472 ||
		!slices.Equal(f.calls[len(want):], []string{volumeCatalog, lun}) {
		t.Fatalf("unexpected explicit volume read: %+v %v %v", volumes, err, f.calls)
	}
	none, err := items[1].Volumes()
	if err != nil || len(none) != 0 || len(f.calls) != len(want)+2 {
		t.Fatalf("unexpected volume read without a declaration: %+v %v %v", none, err, f.calls)
	}
}

func TestServiceRootStorageDoesNotFallBack(t *testing.T) {
	for _, body := range []string{
		`{"StorageServices":{"@odata.id":"/redfish/v1/StorageServices/other"}}`,
		`{"Storage":null,"StorageSystems":{"@odata.id":"/redfish/v1/StorageSystems/other"}}`,
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, body),
		}}
		root, err := gofish.ServiceRoot(f)
		if err != nil {
			t.Fatal(err)
		}
		items, err := root.Storage()
		if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot}) {
			t.Fatalf("unexpected fallback storage or requests: %+v %v %v", items, err, f.calls)
		}
	}
}
