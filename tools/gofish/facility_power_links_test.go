package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFacilityDeclaredDistributionEquipment(t *testing.T) {
	const site = "/redfish/v1/Facilities/site"
	const base = "/redfish/v1/PowerEquipment"
	const rack = base + "/RackPDUs/0"
	const spare = base + "/RackPDUs/1"
	const absent = base + "/RackPDUs/unavailable"
	const floor = base + "/FloorPDUs/0"
	const bus = base + "/ElectricalBuses/0"
	const shelf = base + "/PowerShelves/0"
	const switchgear = base + "/Switchgear/0"
	const transfer = base + "/TransferSwitches/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		site: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PowerDomains":{"@odata.id":%q},"Links":{
			"RackPDUs":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"FloorPDUs":[{"@odata.id":%q}],"ElectricalBuses":[{"@odata.id":%q}],"PowerShelves":[{"@odata.id":%q}],
			"Switchgear":[{"@odata.id":%q}],"TransferSwitches":[{"@odata.id":%q}]
		}}`, site+"/PowerDomains", rack, absent, spare, floor, bus, shelf, switchgear, transfer)),
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","PowerCapacityVA":6000,
			"Metrics":{"@odata.id":%q},"Outlets":{"@odata.id":%q}}`, rack, rack+"/Metrics", rack+"/Outlets")),
		spare:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1"}`, spare)),
		absent: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic facility equipment unavailable"}}`),
	}}
	for uri, kind := range map[string]string{
		floor: "FloorPDU", bus: "Bus", shelf: "PowerShelf", switchgear: "Switchgear", transfer: "AutomaticTransferSwitch",
	} {
		f.routes[uri] = driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":%q}`, uri, kind))
	}
	owner, err := schemas.GetFacility(f, site)
	if err != nil || !slices.Equal(f.calls, []string{site}) {
		t.Fatalf("unexpected owner or implicit request: %+v %v %v", owner, err, f.calls)
	}
	racks, err := owner.RackPDUs()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound ||
		len(racks) != 2 || racks[0].ODataID != rack || racks[0].EquipmentType != "" || racks[0].PowerCapacityVA == nil ||
		*racks[0].PowerCapacityVA != 6000 || racks[1].ODataID != spare {
		t.Fatalf("unexpected direct rack observations or 404: %+v %v", racks, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{rack, absent, spare}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected power-domain, global or nested request: %v", f.calls)
	}
	for _, check := range []struct {
		want string
		read func() ([]*schemas.PowerDistribution, error)
	}{
		{floor, owner.FloorPDUs}, {bus, owner.ElectricalBuses}, {shelf, owner.PowerShelves},
		{switchgear, owner.Switchgear}, {transfer, owner.TransferSwitches},
	} {
		items, err := check.read()
		if err != nil || len(items) != 1 || items[0].ODataID != check.want || items[0].ID != racks[0].ID {
			t.Fatalf("unexpected role identity: want %s, got %+v %v", check.want, items, err)
		}
	}
	if !slices.Equal(f.calls[4:], []string{floor, bus, shelf, switchgear, transfer}) {
		t.Fatalf("unexpected nested equipment read: %v", f.calls)
	}
}

func TestFacilityPowerRolesDoNotFallbackToDomainInventory(t *testing.T) {
	const site = "/redfish/v1/Facilities/site"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		site: driveVolumeReply(http.StatusOK, `{"PowerDomains":{"@odata.id":"/redfish/v1/Facilities/site/PowerDomains"},
			"ElectricalBuses":[{"@odata.id":"/redfish/v1/PowerEquipment/ElectricalBuses/0"}],
			"Links":{"PowerShelves":null,"Switchgear":[],"RackPDUs":[{"@odata.id":"/redfish/v1/PowerEquipment/RackPDUs/0"}]}
		}`),
	}}
	owner, err := schemas.GetFacility(f, site)
	if err != nil {
		t.Fatal(err)
	}
	for _, read := range []func() ([]*schemas.PowerDistribution, error){
		owner.FloorPDUs, owner.ElectricalBuses, owner.PowerShelves, owner.Switchgear, owner.TransferSwitches,
	} {
		result, err := read()
		if err != nil || len(result) != 0 || !slices.Equal(f.calls, []string{site}) {
			t.Fatalf("unexpected role fallback or GET: %+v %v %v", result, err, f.calls)
		}
	}
}
