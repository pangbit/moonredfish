package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"sync"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

// Each URI has its own TestClient response. GetObjects may fetch them concurrently.
type driveVolumeFixture struct {
	schemas.TestClient
	routes map[string]*schemas.TestClient
	mu     sync.Mutex
	calls  []string
}

func (f *driveVolumeFixture) Get(uri string) (*http.Response, error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.calls = append(f.calls, uri)
	route, ok := f.routes[uri]
	if !ok {
		return nil, fmt.Errorf("unregistered fixture URI %q", uri)
	}
	return route.Get(uri)
}

func driveVolumeReply(code int, bodies ...string) *schemas.TestClient {
	replies := make([]any, 0, len(bodies))
	for _, body := range bodies {
		replies = append(replies, volumeFixtureResponse(code, body))
	}
	return &schemas.TestClient{CustomReturnForActions: map[string][]any{
		http.MethodGet: replies,
	}}
}

func TestDriveAssociatedVolumes(t *testing.T) {
	const owner = "/redfish/v1/Drives/disk"
	const base = "/redfish/v1/Storage/demo/Volumes/"
	const first, missing, last = base + "7", base + "5", base + "2"
	driveBody := fmt.Sprintf(`{"Id":"disk","CapacityBytes":1048576,"BlockSizeBytes":4096,"CapableSpeedGbs":22.5,"NegotiatedSpeedGbs":12,"Links":{"Volumes":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}}`, first, missing, last)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:   driveVolumeReply(200, driveBody),
		first:   driveVolumeReply(200, `{"Id":"7","RAIDType":"RAID1"}`),
		missing: driveVolumeReply(404, `{}`),
		last:    driveVolumeReply(200, `{"Id":"2","RAIDType":"RAID5"}`),
	}}
	drive, err := schemas.GetDrive(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	if drive.CapacityBytes == nil || *drive.CapacityBytes != 1048576 ||
		drive.BlockSizeBytes == nil || *drive.BlockSizeBytes != 4096 ||
		drive.CapableSpeedGbs == nil || *drive.CapableSpeedGbs != 22.5 ||
		drive.NegotiatedSpeedGbs == nil || *drive.NegotiatedSpeedGbs != 12 {
		t.Fatal("unexpected drive measurements")
	}
	volumes, err := drive.Volumes()
	if len(volumes) != 2 || volumes[0].ID != "7" || volumes[0].RAIDType != "RAID1" ||
		volumes[1].ID != "2" || volumes[1].RAIDType != "RAID5" {
		t.Fatal("expected both readable volumes in advertised order")
	}
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	// Only result order is guaranteed across concurrent volume GETs.
	slices.Sort(f.calls)
	want := []string{owner, first, missing, last}
	slices.Sort(want)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("GETs = %v, want %v", f.calls, want)
	}
}

func TestDriveWithoutAssociatedVolumes(t *testing.T) {
	f := &driveVolumeFixture{}
	for _, body := range []string{
		`{}`, `{"Links":{}}`, `{"Links":{"Volumes":[]}}`,
		`{"Links":{"Storage":{"@odata.id":"/redfish/v1/Storage/demo"}}}`,
	} {
		var drive schemas.Drive
		if err := json.Unmarshal([]byte(body), &drive); err != nil {
			t.Fatal(err)
		}
		drive.SetClient(f)
		if volumes, err := drive.Volumes(); volumes != nil || err != nil {
			t.Fatalf("%s: expected nil volumes and error, got %v, %v", body, volumes, err)
		}
	}
	if len(f.calls) != 0 {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
