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

func readChassisDriveArchive(t *testing.T) map[string]json.RawMessage {
	t.Helper()
	data, err := os.ReadFile("../fixtures/chassis-drives.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	return archive.Resources
}

func TestDriveLocations(t *testing.T) {
	saved := readChassisDriveArchive(t)
	for _, tc := range []struct {
		id, label, context string
		oldLabels          []string
	}{
		{"B", " BAY B ", "Drawer B", []string{"B-2", "B-1"}},
		{"A", "BAY A", "", nil},
		{"L", "", "", []string{"Legacy L"}},
	} {
		var d schemas.Drive
		if err := json.Unmarshal(saved["/redfish/v1/Drives/"+tc.id], &d); err != nil {
			t.Fatal(err)
		}
		var labels []string
		for _, loc := range d.Location {
			labels = append(labels, loc.PartLocation.ServiceLabel)
		}
		if d.ID != tc.id || !slices.Equal(labels, tc.oldLabels) || (d.Location == nil) != (tc.oldLabels == nil) ||
			d.PhysicalLocation.PartLocation.ServiceLabel != tc.label || d.PhysicalLocation.PartLocationContext != tc.context {
			t.Fatalf("unexpected legacy or physical location on drive %s", tc.id)
		}
		if tc.id == "B" && d.Location[0].PartLocationContext != "Legacy drawer" {
			t.Fatal("expected the legacy row's own context")
		}
	}
}

func TestDriveIdentifiers(t *testing.T) {
	saved := readChassisDriveArchive(t)
	nsid := schemas.Identifier{DurableName: "0007", DurableNameFormat: schemas.NSIDDurableNameFormat}
	vendor := schemas.Identifier{DurableName: " Demo/Slot-B ", DurableNameFormat: "VendorLabel"}
	for _, tc := range []struct {
		id   string
		want []schemas.Identifier
	}{
		{"B", []schemas.Identifier{nsid, vendor, nsid}},
		{"A", []schemas.Identifier{nsid}},
		{"L", nil},
	} {
		var drive schemas.Drive
		if err := json.Unmarshal(saved["/redfish/v1/Drives/"+tc.id], &drive); err != nil {
			t.Fatal(err)
		}
		if drive.ID != tc.id || !slices.Equal(drive.Identifiers, tc.want) || (drive.Identifiers == nil) != (tc.want == nil) {
			t.Fatalf("unexpected identifiers for drive %s: %+v", tc.id, drive.Identifiers)
		}
	}
}

func TestChassisDriveDiscovery(t *testing.T) {
	const owner = "/redfish/v1/Chassis/shelf"
	const page = owner + "/Bays"
	const disk = "/redfish/v1/Drives/"
	saved := readChassisDriveArchive(t)

	legacy := `"Links":{"Drives":[{"@odata.id":"` + disk + `L"}]}`
	modernGets := []string{page, page + "?page=2", disk + "B", disk + "missing", disk + "A"}
	for _, tc := range []struct {
		name, chassis string
		calls, ids    []string
		failed        string
	}{
		{"both", string(saved[owner]), modernGets, []string{"B", "A"}, disk + "missing"},
		{"absent", `{` + legacy + `}`, []string{disk + "L"}, []string{"L"}, ""},
		{"null", `{"Drives":null,` + legacy + `}`, []string{disk + "L"}, []string{"L"}, ""},
		{"empty object", `{"Drives":{},` + legacy + `}`, []string{disk + "L"}, []string{"L"}, ""},
		{"empty URI", `{"Drives":{"@odata.id":""},` + legacy + `}`, []string{disk + "L"}, []string{"L"}, ""},
		{"ID only", `{"Drives":{"Id":"unused"},` + legacy + `}`, []string{disk + "L"}, []string{"L"}, ""},
		{"empty page", `{"Drives":{"href":"` + page + `/empty"},` + legacy + `}`, []string{page + "/empty"}, nil, ""},
		{"unavailable page", `{"Drives":{"@odata.id":"` + page + `/missing"},` + legacy + `}`, []string{page + "/missing"}, nil, page + "/missing"},
		{"legacy partial", `{"Links":{"Drives":[{"@odata.id":"` + disk + `A"},{"@odata.id":"` + disk + `missing"},{"@odata.id":"` + disk + `B"}]}}`, []string{disk + "A", disk + "missing", disk + "B"}, []string{"A", "B"}, disk + "missing"},
		{"neither", "{}", nil, []string{}, ""},
		{"null legacy", `{"Links":{"Drives":null}}`, nil, []string{}, ""},
		{"empty legacy", `{"Links":{"Drives":[]}}`, nil, []string{}, ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
			for uri, body := range saved {
				f.routes[uri] = driveVolumeReply(200, string(body))
			}
			f.routes[owner] = driveVolumeReply(200, tc.chassis)
			f.routes[page+"/empty"] = driveVolumeReply(200, `{"Members":[]}`)
			if tc.failed != "" {
				f.routes[tc.failed] = driveVolumeReply(404, "{}")
			}
			chassis, err := schemas.GetChassis(f, owner)
			if err != nil {
				t.Fatal(err)
			}
			drives, err := chassis.Drives()
			if tc.failed != "" {
				var partial *schemas.CollectionError
				if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[tc.failed]) != http.StatusNotFound {
					t.Fatalf("expected one 404 at %s, got %v", tc.failed, err)
				}
			} else if err != nil {
				t.Fatal(err)
			}
			var ids []string
			for _, drive := range drives {
				ids = append(ids, drive.ID)
			}
			if !slices.Equal(ids, tc.ids) || (drives == nil) != (tc.ids == nil) {
				t.Fatalf("drive IDs %v (nil %t), want %v (nil %t)", ids, drives == nil, tc.ids, tc.ids == nil)
			}
			wantCalls := append([]string{owner}, tc.calls...)
			slices.Sort(wantCalls)
			slices.Sort(f.calls)
			if !slices.Equal(f.calls, wantCalls) {
				t.Fatalf("GETs %v, want %v", f.calls, wantCalls)
			}
		})
	}
}

func TestSavedChassisDriveCount(t *testing.T) {
	for _, tc := range []struct {
		body string
		want int
	}{
		{`{"Links":{"Drives":[{"@odata.id":"/redfish/v1/Drives/A"}],"Drives@odata.count":7}}`, 7},
		{`{"Links":{"Drives@odata.count":9007199254740993}}`, 9007199254740993},
		{`{"Drives@odata.count":0,"Links":{"Drives@odata.count":7}}`, 7},
		{`{"Drives@odata.count":3,"Links":{"Drives@odata.count":7}}`, 3},
		{`{"Drives@odata.count":3}`, 3},
		{`{"Links":{"Drives@odata.count":0}}`, 0},
		{`{"Links":{"Drives@odata.count":null}}`, 0},
		{`{"Links":{"Drives":[]}}`, 0},
	} {
		var c schemas.Chassis
		if err := json.Unmarshal([]byte(tc.body), &c); err != nil {
			t.Fatal(err)
		}
		if c.DrivesCount != tc.want {
			t.Errorf("saved %s: got %d, want %d", tc.body, c.DrivesCount, tc.want)
		}
	}
}

func TestSavedDriveAssetVersions(t *testing.T) {
	for _, tc := range []struct {
		body string
		want [8]string
	}{
		{
			`{"AssetTag":" 0007-DEMO ","SKU":"0003-SKU","PartNumber":"0004-PN","SparePartNumber":"0005-SP","SerialNumber":"0006-SYN","Revision":"REV-01","FirmwareVersion":"0008-FW.a","HardwareVersion":"0009-HW.C"}`,
			[8]string{" 0007-DEMO ", "0003-SKU", "0004-PN", "0005-SP", "0006-SYN", "REV-01", "0008-FW.a", "0009-HW.C"},
		},
		{
			`{"AssetTag":"","SKU":null,"SparePartNumber":"","FirmwareVersion":null,"PartNumber":"0004-PN","Revision":"REV-01"}`,
			[8]string{"", "", "0004-PN", "", "", "REV-01", "", ""},
		},
	} {
		var d schemas.Drive
		if err := json.Unmarshal([]byte(tc.body), &d); err != nil {
			t.Fatal(err)
		}
		got := [8]string{d.AssetTag, d.SKU, d.PartNumber, d.SparePartNumber, d.SerialNumber, d.Revision, d.FirmwareVersion, d.HardwareVersion}
		if got != tc.want {
			t.Errorf("saved drive identity: got %q, want %q", got, tc.want)
		}
	}
}
