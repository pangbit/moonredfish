package main

import (
	"encoding/json"
	"errors"
	"net/http"
	"os"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageGroupVolumeMappings(t *testing.T) {
	const owner = "/redfish/v1/Storage/array"
	const groups = owner + "/AccessSets"
	const volumes = owner + "/Disks"
	const missing = groups + "/unavailable"
	data, err := os.ReadFile("../fixtures/storage-group-mappings.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range archive.Resources {
		f.routes[uri] = driveVolumeReply(200, string(body))
	}
	f.routes[missing] = driveVolumeReply(404, "{}")
	// Volume 41 is mapped by both groups. Only explicit Volume calls read it.
	f.routes[volumes+"/41"] = driveVolumeReply(200, string(archive.Resources[volumes+"/41"]), string(archive.Resources[volumes+"/41"]))
	storage, err := schemas.GetStorage(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	found, err := storage.StorageGroups()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected a single 404 at %s, got %v", missing, err)
	}
	if len(found) != 2 || found[0].ID != "B" || found[0].Name != "Batch clients" || found[1].ID != "A" || found[1].Name != "Archive clients" {
		t.Fatalf("unexpected storage group inventory: %v", found)
	}
	want := []string{owner, groups, groups + "?page=2", groups + "/B", missing, groups + "/A"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("group discovery GETs %v, want %v", f.calls, want)
	}
	f.calls = nil
	for i, targets := range [][]struct{ lun, id string }{
		{{"0007", "41"}, {"0", "09"}}, {{"2", "41"}},
	} {
		rows := found[i].MappedVolumes
		if len(rows) != len(targets) {
			t.Fatalf("group %s returned %d mappings", found[i].ID, len(rows))
		}
		for j, target := range targets {
			volume, err := rows[j].Volume(f)
			if err != nil || volume == nil || volume.ID != target.id || rows[j].LogicalUnitNumber != target.lun {
				t.Fatalf("unexpected mapping for group %s row %d, error %v", found[i].ID, j, err)
			}
		}
	}
	if !slices.Equal(f.calls, []string{volumes + "/41", volumes + "/09", volumes + "/41"}) {
		t.Fatalf("explicit volume GETs %v", f.calls)
	}
}

func TestStorageWithoutGroupDeclaration(t *testing.T) {
	f := &driveVolumeFixture{}
	for _, body := range []string{
		`{"StoragePools":{"@odata.id":"/redfish/v1/Pools"},"Volumes":{"@odata.id":"/redfish/v1/Volumes"},"Connections":{"@odata.id":"/redfish/v1/Connections"}}`,
		`{"StorageGroups":null}`, `{"StorageGroups":{}}`, `{"StorageGroups":{"@odata.id":""}}`,
	} {
		var storage schemas.Storage
		if err := json.Unmarshal([]byte(body), &storage); err != nil {
			t.Fatal(err)
		}
		storage.SetClient(f)
		if groups, err := storage.StorageGroups(); err != nil || groups != nil {
			t.Fatalf("undeclared group collection returned %v, %v", groups, err)
		}
	}
	if len(f.calls) != 0 {
		t.Fatalf("unexpected reads %v", f.calls)
	}
}
