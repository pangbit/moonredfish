package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"os"
	"reflect"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func savedFirmwareResources(t *testing.T) map[string]json.RawMessage {
	t.Helper()
	data, err := os.ReadFile("../fixtures/firmware-related-items.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	return archive.Resources
}

func TestFirmwareSizeAndProtection(t *testing.T) {
	saved := savedFirmwareResources(t)
	const prefix = "/redfish/v1/UpdateService/FirmwareInventory/"
	for _, tc := range []struct {
		id               string
		size             int
		protected, reset bool
	}{{"A", 67108864, true, false}, {"B", 0, false, true}} {
		var item schemas.SoftwareInventory
		if err := json.Unmarshal(saved[prefix+tc.id], &item); err != nil {
			t.Fatal(err)
		}
		if item.SizeBytes == nil || *item.SizeBytes != tc.size || item.WriteProtected != tc.protected || item.ResetRequiredOnUpdate != tc.reset {
			t.Errorf("unexpected saved metadata on %s", tc.id)
		}
	}
	for _, body := range []string{`{"Updateable":true,"Staged":true}`, `{"SizeBytes":null,"WriteProtected":null,"ResetRequiredOnUpdate":null}`} {
		var item schemas.SoftwareInventory
		if err := json.Unmarshal([]byte(body), &item); err != nil {
			t.Fatal(err)
		}
		if item.SizeBytes != nil || item.WriteProtected || item.ResetRequiredOnUpdate {
			t.Fatal("unexpected defaults for unreported fields")
		}
	}
	if strconv.IntSize == 64 {
		for _, value := range []int64{9007199254740993, 9223372036854775807} {
			var item schemas.SoftwareInventory
			if err := json.Unmarshal([]byte(fmt.Sprintf(`{"SizeBytes":%d}`, value)), &item); err != nil {
				t.Fatal(err)
			}
			if item.SizeBytes == nil || int64(*item.SizeBytes) != value {
				t.Fatalf("lost exact image size %d", value)
			}
		}
	}
}

func TestReportedAdditionalVersions(t *testing.T) {
	const prefix = "/redfish/v1/UpdateService/FirmwareInventory/"
	saved := savedFirmwareResources(t)
	var a, b schemas.SoftwareInventory
	if err := json.Unmarshal(saved[prefix+"A"], &a); err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(saved[prefix+"B"], &b); err != nil {
		t.Fatal(err)
	}
	v := a.AdditionalVersions
	if a.Version != "2.8" || b.Version != a.Version || v.BootParameters != "cfg-002" || v.Bootloader != " loader 01 " || v.FactoryConfiguration != "factory.04" || v.Kernel != "DemoOS 6.1 x86_64" || v.Microcode != "0007" || v.OSDistribution != "Demo Linux" {
		t.Fatal("unexpected image or component versions")
	}
	var vendor struct {
		Example struct {
			Build  int
			Tracks []string
		}
	}
	if err := json.Unmarshal(v.OEM, &vendor); err != nil {
		t.Fatal(err)
	}
	if vendor.Example.Build != 17 || !slices.Equal(vendor.Example.Tracks, []string{"test", "stable"}) {
		t.Fatal("unexpected OEM extension")
	}
	for _, body := range []string{string(saved[prefix+"B"]), `{"AdditionalVersions":null}`, `{"AdditionalVersions":{}}`} {
		var image schemas.SoftwareInventory
		if err := json.Unmarshal([]byte(body), &image); err != nil {
			t.Fatal(err)
		}
		v := image.AdditionalVersions
		if v.BootParameters != "" || v.Bootloader != "" || v.FactoryConfiguration != "" || v.Kernel != "" || v.Microcode != "" || v.OSDistribution != "" || v.OEM != nil {
			t.Fatal("expected zero values for unreported component data")
		}
	}
	for _, body := range []string{`{"AdditionalVersions":"2.8"}`, `{"AdditionalVersions":{"Microcode":7}}`} {
		var image schemas.SoftwareInventory
		if err := json.Unmarshal([]byte(body), &image); err == nil {
			t.Fatalf("accepted untyped component version: %s", body)
		}
	}
}

func TestFirmwareRelatedItems(t *testing.T) {
	const items = "/redfish/v1/UpdateService/FirmwareInventory/"
	const nic = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
	const missing = "/redfish/v1/Chassis/rack/NetworkAdapters/unreported"
	const manager = "/redfish/v1/Managers/standby"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range savedFirmwareResources(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, `{}`)
	a, err := schemas.GetSoftwareInventory(f, items+"A")
	if err != nil {
		t.Fatal(err)
	}
	b, err := schemas.GetSoftwareInventory(f, items+"B")
	if err != nil {
		t.Fatal(err)
	}
	if a.Name != "Platform firmware" || a.Version != "2.8" || b.Name != a.Name || b.Version != a.Version {
		t.Fatal("expected identical firmware names and versions")
	}
	if !a.Active || a.Staged || a.VersionScheme != schemas.DotIntegerNotationVersionScheme ||
		b.Active || !b.Staged || b.VersionScheme != schemas.OEMVersionScheme {
		t.Fatal("expected independent flags and version schemes on same-version firmware entries")
	}
	if a.ReleaseDate != "2024-03-11T16:20:30.125+05:30" || a.ReleaseType != schemas.PrototypeReleaseType ||
		b.ReleaseDate != "2024-03-10T00:00:00Z" || b.ReleaseType != schemas.ProductionReleaseType {
		t.Fatal("expected the reported release dates and classifications on the two firmware entries")
	}
	targets, err := a.RelatedItem()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected a single missing target: %v", err)
	}
	if len(targets) != 2 || targets[0].ODataID != nic || targets[1].ODataID != manager {
		t.Fatal("expected the declared adapter and manager in order")
	}
	none, err := b.RelatedItem()
	if err != nil || none != nil {
		t.Fatalf("unexpected inferred targets: %v, %v", none, err)
	}
	want := []string{items + "A", items + "B", nic, missing, manager}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestReportedFirmwareRelease(t *testing.T) {
	for _, tc := range []struct {
		body     string
		wantType schemas.ReleaseType
	}{
		{`{"Version":"2024.03.10","Active":true,"Status":{"State":"Enabled"}}`, ""},
		{`{"ReleaseDate":null,"ReleaseType":null}`, ""},
		{`{"ReleaseType":"Other"}`, schemas.OtherReleaseType},
		{`{"ReleaseDate":"","ReleaseType":"VendorPreview"}`, "VendorPreview"},
	} {
		var item schemas.SoftwareInventory
		if err := json.Unmarshal([]byte(tc.body), &item); err != nil {
			t.Fatal(err)
		}
		if item.ReleaseDate != "" || item.ReleaseType != tc.wantType {
			t.Errorf("got release date %q and type %q for %s", item.ReleaseDate, item.ReleaseType, tc.body)
		}
	}
}

func TestReportedFirmwareState(t *testing.T) {
	var both schemas.SoftwareInventory
	if err := json.Unmarshal([]byte(`{"Version":"1.2.3","Active":true,"Staged":true,"VersionScheme":"VendorFormat"}`), &both); err != nil {
		t.Fatal(err)
	}
	if !both.Active || !both.Staged || both.VersionScheme != "VendorFormat" {
		t.Fatal("unexpected independent flags or scheme")
	}
	for _, body := range []string{`{"Version":"1.2.3","Status":{"State":"Enabled"},"Links":{"ActiveTargets":[{"@odata.id":"/redfish/v1/Managers/bmc"}]}}`, `{"Active":null,"Staged":null,"VersionScheme":null}`} {
		var item schemas.SoftwareInventory
		if err := json.Unmarshal([]byte(body), &item); err != nil {
			t.Fatal(err)
		}
		if item.Active || item.Staged || item.VersionScheme != "" {
			t.Fatal("unexpected state or scheme for an unreported value")
		}
	}
}

func TestUpdateServiceVersionInventory(t *testing.T) {
	const service = "/redfish/v1/UpdateService"
	const firmware = service + "/FirmwareInventory"
	const software = service + "/SoftwareInventory"
	const controller = "/redfish/v1/Systems/node/Storage/array/Controllers/primary"
	for _, kind := range []string{"FirmwareInventory", "SoftwareInventory"} {
		t.Run(kind, func(t *testing.T) {
			path := firmware
			if kind == "SoftwareInventory" {
				path = software
			}
			next := path + "?$skip=2"
			first, missing, last := path+"/B", path+"/unavailable", path+"/A"
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
				schemas.DefaultServiceRoot: driveVolumeReply(200, fmt.Sprintf(`{"UpdateService":{"@odata.id":%q}}`, service)),
				service:                    driveVolumeReply(200, fmt.Sprintf(`{"FirmwareInventory":{"@odata.id":%q},"SoftwareInventory":{"@odata.id":%q}}`, firmware, software)),
				path:                       driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
				next:                       driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
				first:                      driveVolumeReply(200, fmt.Sprintf(`{"Id":"B","Version":"2.8","Status":{"State":"Enabled","Health":"OK"},"RelatedItem":[{"@odata.id":%q}]}`, controller)),
				missing:                    driveVolumeReply(404, `{}`),
				last:                       driveVolumeReply(200, `{"Id":"A","Version":"1.4","Status":{"State":"StandbyOffline"},"RelatedItem":[]}`),
				controller:                 driveVolumeReply(200, fmt.Sprintf(`{"@odata.id":%q,"Id":"primary"}`, controller)),
			}}
			root, err := gofish.ServiceRoot(f)
			if err != nil {
				t.Fatal(err)
			}
			update, err := root.UpdateService()
			if err != nil {
				t.Fatal(err)
			}
			read := update.FirmwareInventory
			if kind == "SoftwareInventory" {
				read = update.SoftwareInventory
			}
			items, err := read()
			var partial *schemas.CollectionError
			if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
				t.Fatalf("expected one missing member at %s, got %v", missing, err)
			}
			if len(items) != 2 || items[0].ID != "B" || items[0].Version != "2.8" || items[0].Status.State != "Enabled" || items[0].Status.Health != "OK" ||
				items[1].ID != "A" || items[1].Version != "1.4" || items[1].Status.State != "StandbyOffline" {
				t.Fatal("unexpected version inventory")
			}
			targets, err := items[0].RelatedItem()
			if err != nil || len(targets) != 1 || targets[0].ODataID != controller {
				t.Fatalf("related controller: %v, %v", targets, err)
			}
		})
	}
}

// GoFish's target slices are private. Inspect the pinned decoder's stored
// strings so this reference check never invokes its client-backed getters.
func TestSavedFirmwareTargetDeclarations(t *testing.T) {
	data, err := os.ReadFile("../fixtures/adapter-controller-firmware.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	const imageKey = "/redfish/v1/UpdateService/FirmwareInventory/"
	const system = "/redfish/v1/Systems/"
	for _, tc := range []struct {
		image                   string
		active, staged, related []string
	}{
		{"A", []string{system + "A", system + "D"}, []string{system + "D", system + "B"}, []string{system + "C", system + "A", system + "B"}},
		{"B", nil, nil, nil},
	} {
		var image schemas.SoftwareInventory
		if err := json.Unmarshal(archive.Resources[imageKey+tc.image], &image); err != nil {
			t.Fatal(err)
		}
		if !image.Active || !image.Staged {
			t.Fatalf("unexpected image flags on %s", tc.image)
		}
		for field, want := range map[string][]string{
			"activeTargets": tc.active, "stagedTargets": tc.staged, "relatedItem": tc.related,
		} {
			values := reflect.ValueOf(image).FieldByName(field)
			if !values.IsValid() || values.Kind() != reflect.Slice || values.Len() != len(want) {
				t.Fatalf("%s: unexpected %s declarations", tc.image, field)
			}
			for i, key := range want {
				if values.Index(i).String() != key {
					t.Fatalf("%s: unexpected %s[%d]", tc.image, field, i)
				}
			}
		}
	}
}
