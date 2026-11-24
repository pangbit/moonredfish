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

func TestVolumeDriveRoles(t *testing.T) {
	const owner = "/redfish/v1/Storage/demo/Volumes/raid"
	const base = "/redfish/v1/Drives/"
	const body = `{
		"@odata.id":"/redfish/v1/Storage/demo/Volumes/raid", "Id":"raid", "RAIDType":"RAID5",
		"Links":{
			"Drives":[{"@odata.id":"/redfish/v1/Drives/m3"},{"@odata.id":"/redfish/v1/Drives/m1"},{"@odata.id":"/redfish/v1/Drives/m2"}],
			"DedicatedSpareDrives":[{"@odata.id":"/redfish/v1/Drives/s2"},{"@odata.id":"/redfish/v1/Drives/s1"}]
		}
	}`
	capacity := map[string]int{"m3": 268435456, "m1": 134217728, "m2": 134217728, "s2": 268435456, "s1": 536870912}
	for _, missing := range []string{"m1", "s2"} {
		t.Run(missing, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{owner: driveVolumeReply(200, body, body)}}
			for id, size := range capacity {
				uri := base + id
				if id == missing {
					f.routes[uri] = driveVolumeReply(404, `{}`)
				} else {
					drive := fmt.Sprintf(`{"@odata.id":%q,"Id":%q,"CapacityBytes":%d,"BlockSizeBytes":4096,"Links":{"Volumes":[{"@odata.id":%q}]}}`, uri, id, size, owner)
					f.routes[uri] = driveVolumeReply(200, drive)
				}
			}
			volume, err := schemas.GetVolume(f, owner)
			if err != nil || volume.RAIDType != "RAID5" {
				t.Fatalf("expected RAID5 volume, got %v", err)
			}
			check := func(drives []*schemas.Drive, err error, advertised []string) {
				t.Helper()
				if slices.Contains(advertised, missing) {
					var partial *schemas.CollectionError
					if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[base+missing]) != http.StatusNotFound {
						t.Fatalf("expected only a 404 at %s, got %v", base+missing, err)
					}
				} else if err != nil {
					t.Fatalf("unexpected error for healthy role: %v", err)
				}
				want := slices.DeleteFunc(slices.Clone(advertised), func(id string) bool { return id == missing })
				if len(drives) != len(want) {
					t.Fatalf("expected %v, got %d drives", want, len(drives))
				}
				for i, id := range want {
					d := drives[i]
					if d.ID != id || d.ODataID != base+id || d.CapacityBytes == nil || *d.CapacityBytes != capacity[id] ||
						d.BlockSizeBytes == nil || *d.BlockSizeBytes != 4096 {
						t.Fatalf("unexpected drive or measurement at %s", id)
					}
				}
			}
			members, err := volume.Drives()
			check(members, err, []string{"m3", "m1", "m2"})
			spares, err := volume.DedicatedSpareDrives()
			check(spares, err, []string{"s2", "s1"})
			healthy := members[0]
			if missing == "m1" {
				healthy = spares[0]
			}
			back, err := healthy.Volumes()
			if err != nil || len(back) != 1 || back[0].ODataID != owner {
				t.Fatalf("expected originating volume, got %v", err)
			}
			want := []string{owner, base + "m3", base + "m1", base + "m2", base + "s2", base + "s1", owner}
			slices.Sort(want)
			slices.Sort(f.calls)
			if !slices.Equal(f.calls, want) {
				t.Fatalf("GETs = %v, want %v", f.calls, want)
			}
		})
	}
}

func TestVolumeWithoutDriveRoles(t *testing.T) {
	f := &driveVolumeFixture{}
	for _, body := range []string{`{}`, `{"Links":{"Drives":[]}}`, `{"Links":{"DedicatedSpareDrives":[]}}`, `{"Links":{"Drives":[],"DedicatedSpareDrives":[]}}`} {
		var volume schemas.Volume
		if err := json.Unmarshal([]byte(body), &volume); err != nil {
			t.Fatal(err)
		}
		volume.SetClient(f)
		for _, read := range []func() ([]*schemas.Drive, error){volume.Drives, volume.DedicatedSpareDrives} {
			if drives, err := read(); drives != nil || err != nil {
				t.Fatalf("%s: expected nil drives and error, got %v, %v", body, drives, err)
			}
		}
	}
	if len(f.calls) != 0 {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
