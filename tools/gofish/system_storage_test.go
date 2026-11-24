package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSystemStorageInventory(t *testing.T) {
	const page = "/redfish/v1/Storage"
	const next = page + "?$skip=2"
	const shelf, missing, array = page + "/shelf", page + "/unavailable", page + "/array"
	const drives = "/redfish/v1/Chassis/rack/Drives/"
	const d2, gone, d1 = drives + "2", drives + "missing", drives + "1"
	client := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		page:    driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, shelf, missing, next)),
		next:    driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, array)),
		shelf:   driveVolumeReply(200, fmt.Sprintf(`{"Id":"shelf","Drives":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}`, d2, gone, d1)),
		missing: driveVolumeReply(404, `{}`),
		array:   driveVolumeReply(200, `{"Id":"array","Volumes":{"@odata.id":"/redfish/v1/Storage/array/Volumes"}}`),
		d2:      driveVolumeReply(200, `{"Id":"2"}`),
		gone:    driveVolumeReply(404, `{}`),
		d1:      driveVolumeReply(200, `{"Id":"1"}`),
	}}
	var system schemas.ComputerSystem
	if err := json.Unmarshal([]byte(`{"Storage":{"@odata.id":"/redfish/v1/Storage"}}`), &system); err != nil {
		t.Fatal(err)
	}
	system.SetClient(client)
	checkFailure := func(err error, uri string) {
		t.Helper()
		var partial *schemas.CollectionError
		if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[uri]) != http.StatusNotFound {
			t.Fatalf("expected one HTTP 404 at %s, got %v", uri, err)
		}
	}
	checkCalls := func(want ...string) {
		t.Helper()
		slices.Sort(want)
		slices.Sort(client.calls)
		if !slices.Equal(want, client.calls) {
			t.Fatalf("GETs = %v, want %v", client.calls, want)
		}
		client.calls = nil
	}
	items, err := system.Storage()
	checkFailure(err, missing)
	if len(items) != 2 || items[0].ID != "shelf" || items[1].ID != "array" {
		t.Fatal("unexpected storage order")
	}
	checkCalls(page, next, shelf, missing, array)
	disks, err := items[0].Drives()
	checkFailure(err, gone)
	if len(disks) != 2 || disks[0].ID != "2" || disks[1].ID != "1" {
		t.Fatal("unexpected direct drive order")
	}
	checkCalls(d2, gone, d1)
}

func TestSystemStorageEmpty(t *testing.T) {
	const page = "/redfish/v1/Storage"
	for _, tc := range []struct {
		name, body string
		calls      []string
	}{
		{"missing", `{}`, nil},
		{"null", `{"Storage":null}`, nil},
		{"array_on_system", `{"Storage":[{"@odata.id":"/redfish/v1/Storage/array"}]}`, nil},
		{"empty_collection", `{"Storage":{"@odata.id":"/redfish/v1/Storage"}}`, []string{page}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			client := &driveVolumeFixture{routes: map[string]*schemas.TestClient{page: driveVolumeReply(200, `{"Members":[]}`)}}
			var system schemas.ComputerSystem
			if err := json.Unmarshal([]byte(tc.body), &system); err != nil {
				t.Fatal(err)
			}
			system.SetClient(client)
			items, err := system.Storage()
			if items != nil || err != nil || !slices.Equal(client.calls, tc.calls) {
				t.Fatalf("items=%v err=%v GETs=%v", items, err, client.calls)
			}
		})
	}
}
