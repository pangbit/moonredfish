package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerDomainDeclaredRackAndFloorPDUs(t *testing.T) {
	const domain = "/redfish/v1/Facilities/site/Power/Inventory/B"
	const rack = "/redfish/v1/PowerEquipment/RackPDUs/0"
	const unavailable = "/redfish/v1/PowerEquipment/RackPDUs/unavailable"
	const spare = "/redfish/v1/PowerEquipment/RackPDUs/1"
	const floor = "/redfish/v1/PowerEquipment/FloorPDUs/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		domain: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"RackPDUs":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"FloorPDUs":[{"@odata.id":%q}],"PowerShelves":[{"@odata.id":"/redfish/v1/PowerEquipment/PowerShelves/unrequested"}]}
		}`, rack, unavailable, spare, floor)),
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":"RackPDU",
			"PowerCapacityVA":6000,"Metrics":{"@odata.id":%q}}`, rack, rack+"/Metrics")),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic PDU unavailable"}}`),
		spare:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1"}`, spare)),
		floor:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":"FloorPDU","Status":{"Health":"Warning"}}`, floor)),
	}}
	owner, err := schemas.GetPowerDomain(f, domain)
	if err != nil || !slices.Equal(f.calls, []string{domain}) {
		t.Fatalf("unexpected domain or implicit requests: %+v %v %v", owner, err, f.calls)
	}
	items, err := owner.RackPDUs()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != rack || items[0].PowerCapacityVA == nil || *items[0].PowerCapacityVA != 6000 ||
		items[1].ODataID != spare || items[1].EquipmentType != "" {
		t.Fatalf("unexpected rack order, capacity or partial failure: %+v %v", items, err)
	}
	actual := slices.Clone(f.calls[1:])
	expected := []string{rack, unavailable, spare}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected other equipment or metrics request: %v", f.calls)
	}
	floorItems, err := owner.FloorPDUs()
	if err != nil || len(floorItems) != 1 || floorItems[0].ODataID != floor ||
		floorItems[0].ID != items[0].ID || floorItems[0].Status.Health != "Warning" ||
		!slices.Equal(f.calls[4:], []string{floor}) {
		t.Fatalf("unexpected independent floor identity or GET: %+v %v %v", floorItems, err, f.calls)
	}
}

func TestPowerDomainNoFallbackPDUInventory(t *testing.T) {
	const domain = "/redfish/v1/Facilities/site/Power/Inventory/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		domain: driveVolumeReply(http.StatusOK, `{
			"RackPDUs":[{"@odata.id":"/redfish/v1/PowerEquipment/RackPDUs/0"}],
			"Links":{"FloorPDUs":null,"ElectricalBuses":[{"@odata.id":"/redfish/v1/PowerEquipment/ElectricalBuses/0"}]}
		}`),
	}}
	owner, err := schemas.GetPowerDomain(f, domain)
	if err != nil {
		t.Fatal(err)
	}
	racks, rackErr := owner.RackPDUs()
	floors, floorErr := owner.FloorPDUs()
	if rackErr != nil || len(racks) != 0 || floorErr != nil || len(floors) != 0 || !slices.Equal(f.calls, []string{domain}) {
		t.Fatalf("unexpected inferred PDU inventory: %+v %v %+v %v %v", racks, rackErr, floors, floorErr, f.calls)
	}
}
