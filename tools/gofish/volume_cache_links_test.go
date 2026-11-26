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

func TestVolumeCacheLinks(t *testing.T) {
	const base = "/redfish/v1/Storage/array/Volumes/"
	const owner, b, a = base + "4", base + "9", base + "2"
	const missing, retired = base + "unavailable", base + "retired"
	data, err := os.ReadFile("../fixtures/volume-cache-links.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range archive.Resources {
		// The owner is read again only on the explicit source lookup below.
		f.routes[uri] = driveVolumeReply(200, string(body), string(body))
	}
	f.routes[missing] = driveVolumeReply(404, "{}")
	f.routes[retired] = driveVolumeReply(404, "{}")
	volume, err := schemas.GetVolume(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	members, err := volume.CacheDataVolumes()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("wanted one missing data volume at %s, got %v", missing, err)
	}
	if len(members) != 2 || members[0].ID != "9" || members[1].ID != "2" {
		t.Fatal("expected readable volumes 9 and 2 in order")
	}
	want := []string{owner, b, missing, a}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("GETs %v, want %v", f.calls, want)
	}
	f.calls = nil
	source, err := members[0].CacheVolumeSource()
	if err != nil || source == nil || source.ID != "4" {
		t.Fatalf("unexpected cache volume source: %v, %v", source, err)
	}
	unavailable, err := members[1].CacheVolumeSource()
	if unavailable != nil || status(err) != http.StatusNotFound || !slices.Equal(f.calls, []string{owner, retired}) {
		t.Fatalf("wanted only the two declared source GETs and a 404, got %v, %v", f.calls, err)
	}
}

func TestVolumeCacheDeclarations(t *testing.T) {
	f := &driveVolumeFixture{}
	for _, body := range []string{
		`{"CacheVolumeSource":{"@odata.id":"/redfish/v1/Unused"},"CacheDataVolumes":[{"@odata.id":"/redfish/v1/Unused"}]}`,
		`{"Links":{"CacheVolumeSource":null,"CacheDataVolumes":null}}`,
		`{"Links":{"CacheVolumeSource":{"@odata.id":""},"CacheDataVolumes":[]}}`,
	} {
		var volume schemas.Volume
		if err := json.Unmarshal([]byte(body), &volume); err != nil {
			t.Fatal(err)
		}
		volume.SetClient(f)
		items, err := volume.CacheDataVolumes()
		if err != nil || items != nil {
			t.Fatalf("wanted nil data volumes, got %v, %v", items, err)
		}
		source, err := volume.CacheVolumeSource()
		if err != nil || source != nil || len(f.calls) != 0 {
			t.Fatalf("wanted no source GET, got %v, %v", f.calls, err)
		}
	}
}
