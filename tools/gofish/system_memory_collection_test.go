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

func TestSystemMemoryRetainsReadableDIMMs(t *testing.T) {
	const system = "/redfish/v1/Systems/demo"
	const page = system + "/Memory"
	const next = page + "?$skip=2"
	const first, missing, last = page + "/B", page + "/missing", page + "/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		system:  driveVolumeReply(200, fmt.Sprintf(`{"Id":"demo","Memory":{"@odata.id":%q}}`, page)),
		page:    driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:    driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first:   driveVolumeReply(200, `{"Id":"B","DeviceLocator":"DIMM B1","CapacityMiB":32768,"OperatingSpeedMhz":3200,"Status":{"Health":"OK"}}`),
		missing: driveVolumeReply(404, `{}`),
		last:    driveVolumeReply(200, `{"Id":"A","DeviceLocator":"DIMM A1","CapacityMiB":16384,"OperatingSpeedMhz":2933,"Status":{"Health":"Warning"}}`),
	}}
	s, err := schemas.GetComputerSystem(f, system)
	if err != nil {
		t.Fatal(err)
	}
	modules, err := s.Memory()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("unexpected DIMM errors: %v", err)
	}
	if len(modules) != 2 {
		t.Fatalf("got %d DIMMs", len(modules))
	}
	for i, w := range []struct {
		id, slot, health string
		capacity, speed  int
	}{{"B", "DIMM B1", "OK", 32768, 3200}, {"A", "DIMM A1", "Warning", 16384, 2933}} {
		m := modules[i]
		if m.ID != w.id || m.DeviceLocator != w.slot || string(m.Status.Health) != w.health || m.CapacityMiB == nil || *m.CapacityMiB != w.capacity || m.OperatingSpeedMhz == nil || *m.OperatingSpeedMhz != w.speed {
			t.Fatalf("unexpected memory at position %d", i)
		}
	}
	want := []string{system, page, next, first, missing, last}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("GETs = %v, want %v", f.calls, want)
	}
}

func TestSystemMemoryEmptyOrUnadvertised(t *testing.T) {
	const page = "/redfish/v1/Systems/demo/Memory"
	for _, tc := range []struct {
		body string
		want []string
	}{{`{"Id":"demo"}`, nil}, {fmt.Sprintf(`{"Memory":{"@odata.id":%q}}`, page), []string{page}}} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			page: driveVolumeReply(200, `{"Members":[]}`),
		}}
		var system schemas.ComputerSystem
		if err := json.Unmarshal([]byte(tc.body), &system); err != nil {
			t.Fatal(err)
		}
		system.SetClient(f)
		modules, err := system.Memory()
		if modules != nil || err != nil || !slices.Equal(f.calls, tc.want) {
			t.Fatalf("%s: unexpected modules %v, error %v or GETs %v", tc.body, modules, err, f.calls)
		}
	}
}
