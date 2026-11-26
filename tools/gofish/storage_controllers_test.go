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

func TestStorageControllersWithoutVolumes(t *testing.T) {
	const shelf = "/redfish/v1/Systems/node/Storage/shelf"
	const modules = shelf + "/Modules"
	const first, missing, last = modules + "/B", modules + "/unavailable", modules + "/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		shelf:   driveVolumeReply(200, fmt.Sprintf(`{"Id":"shelf","Controllers":{"@odata.id":%q}}`, modules)),
		modules: driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}`, first, missing, last)),
		first:   driveVolumeReply(200, `{"Id":"B","Model":"Shelf B","FirmwareVersion":"02.01"}`),
		missing: driveVolumeReply(404, `{}`),
		last:    driveVolumeReply(200, `{"Id":"A","Model":"Shelf A","FirmwareVersion":"01.08"}`),
	}}
	storage, err := schemas.GetStorage(f, shelf)
	if err != nil {
		t.Fatal(err)
	}
	controllers, err := storage.Controllers()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one missing controller at %s, got %v", missing, err)
	}
	if len(controllers) != 2 ||
		controllers[0].ID != "B" || controllers[0].Model != "Shelf B" || controllers[0].FirmwareVersion != "02.01" ||
		controllers[1].ID != "A" || controllers[1].Model != "Shelf A" || controllers[1].FirmwareVersion != "01.08" {
		t.Fatal("expected the two readable shelf controllers in declared order")
	}
	want := []string{shelf, modules, first, missing, last}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("GETs = %v, want %v", f.calls, want)
	}
}

func TestEmbeddedStorageControllers(t *testing.T) {
	const shelf = "/redfish/v1/Storage/shelf"
	const body = `{"@odata.type":"#Storage.v1_12_0.Storage","Id":"shelf","StorageControllers":[
		{"MemberId":"007","Model":"Shelf B","FirmwareVersion":"02.01"},
		{"MemberId":"02","Model":"Shelf A","FirmwareVersion":"01.08"}]}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{shelf: driveVolumeReply(200, body)}}
	s, err := schemas.GetStorage(f, shelf)
	if err != nil {
		t.Fatal(err)
	}
	rows := s.StorageControllers
	if len(rows) != 2 || rows[0].Model != "Shelf B" || rows[0].FirmwareVersion != "02.01" ||
		rows[1].Model != "Shelf A" || rows[1].FirmwareVersion != "01.08" {
		t.Fatal("expected both embedded models and firmware versions in array order")
	}
	// The slice element above has no MemberID field. The legacy row type does.
	var legacy struct {
		StorageControllers []schemas.StorageStorageController
	}
	if err := json.Unmarshal([]byte(body), &legacy); err != nil {
		t.Fatal(err)
	}
	if len(legacy.StorageControllers) != 2 || legacy.StorageControllers[0].MemberID != "007" ||
		legacy.StorageControllers[1].MemberID != "02" {
		t.Fatal("expected the original local member IDs")
	}
	linked, err := s.Controllers()
	if err != nil || linked != nil || !slices.Equal(f.calls, []string{shelf}) {
		t.Fatalf("unexpected linked controllers or requests: %v, %v, %v", linked, err, f.calls)
	}
}
