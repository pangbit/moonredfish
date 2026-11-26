package main

import (
	"encoding/json"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedChassisAndAdapterLocations(t *testing.T) {
	// Each pair is an independent observation of the same enclosure and its adapter.
	const rack = `{"Location":{"PartLocation":{"ServiceLabel":"RACK-4"},"PartLocationContext":"Room 4"}}`
	const card = `{"Location":{"PartLocation":{"ServiceLabel":" NIC A "},"PartLocationContext":"Rear riser"},"Controllers":[{"Location":{"PartLocation":{"ServiceLabel":"Controller 1"},"PartLocationContext":"Adapter board"}}]}`
	const controllerOnly = `{"Controllers":[{"Location":{"PartLocation":{"ServiceLabel":"Controller 1"},"PartLocationContext":"Adapter board"}}]}`
	for _, tc := range []struct {
		name, chassis, adapter, chassisLabel, chassisContext, adapterLabel, adapterContext string
	}{
		{"both", rack, card, "RACK-4", "Room 4", " NIC A ", "Rear riser"},
		{"chassis_only", rack, controllerOnly, "RACK-4", "Room 4", "", ""},
		{"adapter_only", "{}", card, "", "", " NIC A ", "Rear riser"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var c schemas.Chassis
			var a schemas.NetworkAdapter
			if err := json.Unmarshal([]byte(tc.chassis), &c); err != nil {
				t.Fatal(err)
			}
			if err := json.Unmarshal([]byte(tc.adapter), &a); err != nil {
				t.Fatal(err)
			}
			if c.Location.PartLocation.ServiceLabel != tc.chassisLabel || c.Location.PartLocationContext != tc.chassisContext {
				t.Fatalf("unexpected chassis location: %+v", c.Location)
			}
			if a.Location.PartLocation.ServiceLabel != tc.adapterLabel || a.Location.PartLocationContext != tc.adapterContext {
				t.Fatalf("unexpected adapter location: %+v", a.Location)
			}
			if len(a.Controllers) != 1 || a.Controllers[0].Location.PartLocation.ServiceLabel != "Controller 1" || a.Controllers[0].Location.PartLocationContext != "Adapter board" {
				t.Fatal("expected the controller's independent location")
			}
		})
	}
}
