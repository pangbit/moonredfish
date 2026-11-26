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

func TestVolumeAllocatedPools(t *testing.T) {
	const base = "/redfish/v1/Storage/array"
	const owner, page, pools = base + "/Volumes/V", base + "/Allocations/V", base + "/Pools/"
	const missing = pools + "unavailable"
	data, err := os.ReadFile("../fixtures/volume-allocated-pools.json")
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
	volume, err := schemas.GetVolume(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	found, err := volume.AllocatedPools()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("wanted one failure at %s, got %v", missing, err)
	}
	if len(found) != 2 || found[0].ID != "B" || found[1].ID != "A" ||
		found[0].Capacity.Data.AllocatedBytes == nil || int64(*found[0].Capacity.Data.AllocatedBytes) != 9007199254740993 ||
		found[1].Status.Health != "Warning" {
		t.Fatal("expected B's exact capacity followed by A's reported health")
	}
	// Members can be fetched concurrently; the returned pool order is fixed.
	want := []string{owner, page, page + "?page=2", pools + "B", missing, pools + "A"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("GETs = %v, want %v", f.calls, want)
	}
}

func TestVolumeAllocatedPoolsWithoutODataID(t *testing.T) {
	const provider = "/redfish/v1/Storage/array/Pools/provider"
	const empty = "/redfish/v1/Storage/array/Allocations/empty"
	for _, tc := range []struct {
		name, body string
		want       []string
	}{
		{"other relationships only", `{"Links":{"ProvidingStoragePool":{"@odata.id":"` + provider + `"}},"CapacitySources":[{"ProvidingPools":{"@odata.id":"` + provider + `"}}]}`, nil},
		{"null", `{"AllocatedPools":null}`, nil},
		{"empty URI", `{"AllocatedPools":{"@odata.id":""}}`, nil},
		{"href only", `{"AllocatedPools":{"href":"` + empty + `"}}`, []string{empty}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{empty: driveVolumeReply(200, `{"Members":[]}`)}}
			var volume schemas.Volume
			if err := json.Unmarshal([]byte(tc.body), &volume); err != nil {
				t.Fatal(err)
			}
			volume.SetClient(f)
			found, err := volume.AllocatedPools()
			if found != nil || err != nil || !slices.Equal(f.calls, tc.want) {
				t.Fatalf("pools %v, error %v, GETs %v", found, err, f.calls)
			}
		})
	}
}
