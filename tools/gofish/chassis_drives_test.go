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

func TestDriveIdentifiers(t *testing.T) {
	data, err := os.ReadFile("../fixtures/chassis-drives.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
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
		if err := json.Unmarshal(archive.Resources["/redfish/v1/Drives/"+tc.id], &drive); err != nil {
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
	data, err := os.ReadFile("../fixtures/chassis-drives.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}

	legacy := `"Links":{"Drives":[{"@odata.id":"` + disk + `L"}]}`
	modernGets := []string{page, page + "?page=2", disk + "B", disk + "missing", disk + "A"}
	for _, tc := range []struct {
		name, chassis string
		calls, ids    []string
		failed        string
	}{
		{"both", string(archive.Resources[owner]), modernGets, []string{"B", "A"}, disk + "missing"},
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
			for uri, body := range archive.Resources {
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
