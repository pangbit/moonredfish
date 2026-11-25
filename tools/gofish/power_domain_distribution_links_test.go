package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerDomainDeclaredDistributionRoles(t *testing.T) {
	const domain = "/redfish/v1/Facilities/site/Power/Inventory/B"
	const bus = "/redfish/v1/PowerEquipment/Buses/0"
	const missing = "/redfish/v1/PowerEquipment/Buses/unavailable"
	const another = "/redfish/v1/PowerEquipment/Buses/1"
	const shelf = "/redfish/v1/PowerEquipment/Shelves/0"
	const switchgear = "/redfish/v1/PowerEquipment/Switchgear/0"
	const transfer = "/redfish/v1/PowerEquipment/Transfer/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		domain: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"ElectricalBuses":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"PowerShelves":[{"@odata.id":%q}],"Switchgear":[{"@odata.id":%q}],"TransferSwitches":[{"@odata.id":%q}],
			"ManagedBy":[{"@odata.id":"/redfish/v1/Managers/ignored"}]}
		}`, bus, missing, another, shelf, switchgear, transfer)),
		bus:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":"Bus","PowerCapacityVA":0}`, bus)),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic electrical bus unavailable"}}`),
		another: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1"}`, another)),
		shelf:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":"PowerShelf","PowerCapacityVA":null}`, shelf)),
		switchgear: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Status":{"Health":"Warning"},"Mains":{"@odata.id":%q}}`,
			switchgear, switchgear+"/Inputs")),
		transfer: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":"ManualTransferSwitch"}`, transfer)),
	}}
	owner, err := schemas.GetPowerDomain(f, domain)
	if err != nil || !slices.Equal(f.calls, []string{domain}) {
		t.Fatalf("unexpected owner or implicit requests: %+v %v %v", owner, err, f.calls)
	}
	buses, err := owner.ElectricalBuses()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(buses) != 2 || buses[0].ODataID != bus || buses[0].PowerCapacityVA == nil || *buses[0].PowerCapacityVA != 0 ||
		buses[1].ODataID != another {
		t.Fatalf("unexpected bus report, order or partial failure: %+v %v", buses, err)
	}
	expected := []string{bus, missing, another}
	actual := slices.Clone(f.calls[1:])
	slices.Sort(expected)
	slices.Sort(actual)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected other bus or nested request: %v", f.calls)
	}
	s, err := owner.PowerShelves()
	if err != nil || len(s) != 1 || s[0].ODataID != shelf || s[0].PowerCapacityVA != nil {
		t.Fatalf("unexpected shelf result: %+v %v", s, err)
	}
	g, err := owner.Switchgear()
	if err != nil || len(g) != 1 || g[0].ODataID != switchgear || g[0].EquipmentType != "" || g[0].Status.Health != "Warning" {
		t.Fatalf("unexpected switchgear result: %+v %v", g, err)
	}
	x, err := owner.TransferSwitches()
	if err != nil || len(x) != 1 || x[0].ODataID != transfer || x[0].ID != s[0].ID ||
		x[0].EquipmentType != "ManualTransferSwitch" || !slices.Equal(f.calls[4:], []string{shelf, switchgear, transfer}) {
		t.Fatalf("unexpected transfer switch or nested device requests: %+v %v %v", x, err, f.calls)
	}
}

func TestPowerDomainMissingDistributionRolesDoNotFallback(t *testing.T) {
	const domain = "/redfish/v1/Facilities/site/Power/Inventory/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		domain: driveVolumeReply(http.StatusOK, `{
			"ElectricalBuses":[{"@odata.id":"/redfish/v1/PowerEquipment/Buses/0"}],
			"Links":{"PowerShelves":null,"Switchgear":[],"RackPDUs":[{"@odata.id":"/redfish/v1/PowerEquipment/RackPDUs/0"}]}
		}`),
	}}
	owner, err := schemas.GetPowerDomain(f, domain)
	if err != nil {
		t.Fatal(err)
	}
	for _, fetch := range []func() ([]*schemas.PowerDistribution, error){
		owner.ElectricalBuses, owner.PowerShelves, owner.Switchgear, owner.TransferSwitches,
	} {
		items, err := fetch()
		if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{domain}) {
			t.Fatalf("unexpected inferred equipment or GET: %+v %v %v", items, err, f.calls)
		}
	}
}
