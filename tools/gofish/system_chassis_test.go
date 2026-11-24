package main

import (
	"encoding/json"
	"fmt"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSystemChassisLinks(t *testing.T) {
	const node, peer = "/redfish/v1/Systems/node", "/redfish/v1/Systems/peer"
	const base = "/redfish/v1/Chassis/"
	const rack, bay, shared = base + "rack", base + "bay", base + "shared"
	sharedBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"shared"}`, shared)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		node:   driveVolumeReply(200, fmt.Sprintf(`{"Id":"node","Links":{"Chassis":[{"@odata.id":%q},{"@odata.id":%q}]}}`, rack, shared)),
		peer:   driveVolumeReply(200, fmt.Sprintf(`{"Id":"peer","Links":{"Chassis":[{"@odata.id":%q},{"@odata.id":%q}]}}`, bay, shared)),
		rack:   driveVolumeReply(200, fmt.Sprintf(`{"@odata.id":%q,"Id":"rack"}`, rack)),
		bay:    driveVolumeReply(200, fmt.Sprintf(`{"@odata.id":%q,"Id":"bay"}`, bay)),
		shared: driveVolumeReply(200, sharedBody, sharedBody),
	}}
	for _, tc := range []struct {
		system string
		want   []string
	}{{node, []string{rack, shared}}, {peer, []string{bay, shared}}} {
		system, err := schemas.GetComputerSystem(f, tc.system)
		if err != nil {
			t.Fatal(err)
		}
		items, err := system.Chassis()
		if err != nil {
			t.Fatal(err)
		}
		var got []string
		for _, item := range items {
			got = append(got, item.ODataID)
		}
		if !slices.Equal(got, tc.want) {
			t.Fatalf("%s: got %v, want %v", tc.system, got, tc.want)
		}
	}
}

func TestSystemWithoutChassisLinks(t *testing.T) {
	f := &driveVolumeFixture{}
	for _, body := range []string{`{}`, `{"Links":{}}`, `{"Links":{"Chassis":null}}`, `{"Links":{"Chassis":[]}}`} {
		var system schemas.ComputerSystem
		if err := json.Unmarshal([]byte(body), &system); err != nil {
			t.Fatal(err)
		}
		system.SetClient(f)
		items, err := system.Chassis()
		if err != nil || items != nil {
			t.Fatalf("%s: got %v, %v", body, items, err)
		}
	}
	if len(f.calls) != 0 {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}
