package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"os"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func savedControllerInventory(t *testing.T) map[string]json.RawMessage {
	t.Helper()
	data, err := os.ReadFile("../fixtures/controller-inventory.json")
	if err != nil {
		t.Fatal(err)
	}
	var saved struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &saved); err != nil {
		t.Fatal(err)
	}
	return saved.Resources
}

func TestReportedControllerInventory(t *testing.T) {
	const array = "/redfish/v1/Storage/array"
	const volumeURI = array + "/Volumes/V1"
	const controls = array + "/Controllers/"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range savedControllerInventory(t) {
		f.routes[uri] = driveVolumeReply(200, string(body))
	}
	volume, err := schemas.GetVolume(f, volumeURI)
	if err != nil {
		t.Fatal(err)
	}
	controllers, err := volume.Controllers()
	if err != nil || len(controllers) != 2 || controllers[0].ID != "A" || controllers[1].ID != "B" {
		t.Fatalf("expected controllers A and B: %v", err)
	}
	a, b := controllers[0], controllers[1]
	id := schemas.Identifier{DurableName: "0007", DurableNameFormat: schemas.NSIDDurableNameFormat}
	label := schemas.Identifier{DurableName: " Controller A ", DurableNameFormat: "VendorLabel"}
	if !slices.Equal(a.Identifiers, []schemas.Identifier{id, label, id}) || a.Location.PartLocation.ServiceLabel != " BAY 01 " || a.Location.PartLocationContext != "Drawer 02" {
		t.Fatal("unexpected controller A identity or location")
	}
	if b.Identifiers != nil || b.Location.PartLocation.ServiceLabel != "" || b.Location.PartLocationContext != "" {
		t.Fatal("unexpected identity or location on controller B")
	}
	if len(volume.Identifiers) != 1 || volume.Identifiers[0].DurableName != "volume-only" {
		t.Fatal("expected a separate volume identifier")
	}
	want := []string{volumeURI, controls + "A", controls + "B"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("unexpected inventory reads: %v", f.calls)
	}
}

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

func TestSavedStorageArrayCounts(t *testing.T) {
	saved := savedControllerInventory(t)
	for _, tc := range []struct {
		body json.RawMessage
		want [3]int
	}{
		{saved["/redfish/v1/Storage/count-demo"], [3]int{7, 0, 5}},
		{json.RawMessage(`{"Drives":[],"Drives@odata.count":9007199254740993,"Redundancy@odata.count":0,"StorageControllers@odata.count":9223372036854775807}`), [3]int{9007199254740993, 0, 9223372036854775807}},
		{json.RawMessage(`{"Drives@odata.count":0,"Redundancy@odata.count":9007199254740993,"StorageControllers@odata.count":null}`), [3]int{0, 9007199254740993, 0}},
		{json.RawMessage(`{"Drives@odata.count":null,"Status":{"Health":"OK"},"StorageControllers":[{"MemberId":"one"}],"Controllers@odata.count":3}`), [3]int{}},
	} {
		var s schemas.Storage
		if err := json.Unmarshal(tc.body, &s); err != nil {
			t.Fatal(err)
		}
		if got := [3]int{s.DrivesCount, s.RedundancyCount, s.StorageControllersCount}; got != tc.want {
			t.Errorf("reported Storage counts: got %v, want %v", got, tc.want)
		}
	}
}

func TestSavedModernControllerAssetStrings(t *testing.T) {
	for _, tc := range []struct {
		body string
		want [5]string
	}{
		{
			`{"Manufacturer":" Demo Controller Works ","PartNumber":"0004-PN","SKU":"0003-SKU","SerialNumber":"0006-SYN","AssetTag":" 0007-DEMO "}`,
			[5]string{" Demo Controller Works ", "0004-PN", "0003-SKU", "0006-SYN", " 0007-DEMO "},
		},
		{`{"Manufacturer":"","PartNumber":null,"SerialNumber":"","AssetTag":null}`, [5]string{}},
		{`{"Id":"B","Model":"Controller B"}`, [5]string{}},
	} {
		var controller schemas.StorageController
		if err := json.Unmarshal([]byte(tc.body), &controller); err != nil {
			t.Fatal(err)
		}
		got := [5]string{controller.Manufacturer, controller.PartNumber, controller.SKU, controller.SerialNumber, controller.AssetTag}
		if got != tc.want {
			t.Errorf("controller asset strings: got %q, want %q", got, tc.want)
		}
	}
}

func TestSavedModernControllerInterface(t *testing.T) {
	const body = `{"IsLogical":false,"SpeedGbps":22.5,"PCIeInterface":{"PCIeType":"Gen4","MaxPCIeType":"Gen5","LanesInUse":4,"MaxLanes":8}}`
	var controller schemas.StorageController
	if err := json.Unmarshal([]byte(body), &controller); err != nil {
		t.Fatal(err)
	}
	if controller.IsLogical || controller.SpeedGbps == nil || *controller.SpeedGbps != 22.5 {
		t.Fatal("unexpected controller type or storage bus speed")
	}
	host := controller.PCIeInterface
	if host.PCIeType != "Gen4" || host.MaxPCIeType != "Gen5" ||
		host.LanesInUse == nil || *host.LanesInUse != 4 || host.MaxLanes == nil || *host.MaxLanes != 8 {
		t.Fatalf("unexpected host PCIe interface: %+v", host)
	}
	var logical schemas.StorageController
	if err := json.Unmarshal([]byte(`{"IsLogical":true,"SpeedGbps":0,"PCIeInterface":{}}`), &logical); err != nil {
		t.Fatal(err)
	}
	if !logical.IsLogical || logical.SpeedGbps == nil || *logical.SpeedGbps != 0 || logical.PCIeInterface.LanesInUse != nil {
		t.Fatal("lost logical flag, zero bus speed or omitted lane count")
	}
	for _, saved := range []string{`{}`, `{"IsLogical":null,"SpeedGbps":null,"PCIeInterface":null}`} {
		var empty schemas.StorageController
		if err := json.Unmarshal([]byte(saved), &empty); err != nil {
			t.Fatal(err)
		}
		if empty.IsLogical || empty.SpeedGbps != nil || empty.PCIeInterface.PCIeType != "" || empty.PCIeInterface.MaxLanes != nil {
			t.Fatal("unexpected Go zero values for absent or null properties")
		}
	}
}

func TestSavedStorageIdentifiers(t *testing.T) {
	const uuid = "00000000-0000-4000-8000-00000000aB01"
	first := schemas.Identifier{DurableName: uuid, DurableNameFormat: schemas.UUIDDurableNameFormat}
	for _, tc := range []struct {
		body string
		want []schemas.Identifier
	}{
		{`{"Identifiers":[{"DurableName":"00000000-0000-4000-8000-00000000aB01","DurableNameFormat":"UUID"},null,{"DurableNameFormat":"FutureFormat"},{"DurableName":"00000000-0000-4000-8000-00000000aB01","DurableNameFormat":"UUID"}]}`,
			[]schemas.Identifier{first, {}, {DurableNameFormat: "FutureFormat"}, first}},
		{`{"Id":"only-record-id","StorageControllers":[{"MemberId":"one","Identifiers":[{"DurableName":"embedded-only"}]}]}`, nil},
		{`{"Identifiers":null}`, nil},
		{`{"Identifiers":[]}`, []schemas.Identifier{}},
	} {
		var subsystem schemas.Storage
		if err := json.Unmarshal([]byte(tc.body), &subsystem); err != nil {
			t.Fatal(err)
		}
		if (subsystem.Identifiers == nil) != (tc.want == nil) || !slices.Equal(subsystem.Identifiers, tc.want) {
			t.Errorf("storage identifiers: got %#v, want %#v", subsystem.Identifiers, tc.want)
		}
	}
}
