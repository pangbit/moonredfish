package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedPCIeDeviceSlots(t *testing.T) {
	const system = "/redfish/v1/Systems/node"
	const card = "/redfish/v1/Chassis/rack/PCIeDevices/card"
	const empty = "/redfish/v1/Chassis/rack/PCIeDevices/empty-slot"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		system: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PCIeDevices":[{"@odata.id":%q},{"@odata.id":%q}]}`, card, empty)),
		card: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"card","Status":{"State":"Enabled"},
			"PCIeInterface":{"PCIeType":"Gen4","LanesInUse":8,"MaxLanes":16},
			"Slot":{"Location":{"PartLocation":{"ServiceLabel":"SLOT 1"}},"SlotType":"FullLength",
			 "PCIeType":"Gen5","Lanes":16,"LaneSplitting":"Bifurcated","HotPluggable":false},
			"Links":{"Chassis":[{"@odata.id":"/redfish/v1/Chassis/rack"}]}
		}`, card)),
		empty: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"empty-slot","Status":{"State":"Absent"},
			"Slot":{"Location":{"PartLocation":{"ServiceLabel":"SLOT 2"}},"SlotType":"LowProfile",
			 "PCIeType":"Gen4","Lanes":8,"HotPluggable":null}
		}`, empty)),
	}}
	host, err := schemas.GetComputerSystem(f, system)
	if err != nil {
		t.Fatal(err)
	}
	items, err := host.PCIeDevices()
	if err != nil || len(items) != 2 || items[0].ODataID != card || items[1].ODataID != empty {
		t.Fatalf("unexpected PCIe device reports: %+v %v", items, err)
	}
	a, b := items[0], items[1]
	if a.Status.State != "Enabled" || a.Slot.Location.PartLocation.ServiceLabel != "SLOT 1" ||
		a.Slot.SlotType != "FullLength" || a.Slot.PCIeType != "Gen5" || a.Slot.Lanes == nil ||
		*a.Slot.Lanes != 16 || a.Slot.LaneSplitting != "Bifurcated" || a.Slot.HotPluggable ||
		a.PCIeInterface.PCIeType != "Gen4" || a.PCIeInterface.LanesInUse == nil || *a.PCIeInterface.LanesInUse != 8 {
		t.Fatalf("unexpected card status, slot capability or negotiated interface: %+v", a)
	}
	if b.Status.State != "Absent" || b.Slot.Location.PartLocation.ServiceLabel != "SLOT 2" ||
		b.Slot.SlotType != "LowProfile" || b.Slot.PCIeType != "Gen4" || b.Slot.Lanes == nil ||
		*b.Slot.Lanes != 8 || b.Slot.HotPluggable || b.PCIeInterface.LanesInUse != nil {
		t.Fatalf("unexpected empty location metadata: %+v", b)
	}
	actual := slices.Clone(f.calls)
	expected := []string{system, card, empty}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected external inventory call from reading local slot fields: %v", f.calls)
	}
}
