package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisDirectDistributionAndSupplyingOutlets(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const distribution = "/redfish/v1/PowerEquipment/RackPDUs/0"
	const outlet = "/redfish/v1/PowerEquipment/FloorPDUs/0/Outlets/0"
	const missing = "/redfish/v1/PowerEquipment/FloorPDUs/0/Outlets/unavailable"
	const redundant = "/redfish/v1/PowerEquipment/FloorPDUs/1/Outlets/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"PowerDistribution":{"@odata.id":%q},
			"PowerOutlets":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"PoweredBy":[{"@odata.id":"/redfish/v1/Chassis/previous"}],"ContainedBy":{"@odata.id":"/redfish/v1/Chassis/parent"}
		}}`, distribution, outlet, missing, redundant)),
		distribution: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","EquipmentType":"RackPDU",
			"PowerCapacityVA":6000,"Outlets":{"@odata.id":%q}}`, distribution, distribution+"/unexpected-outlet-list")),
		outlet:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","VoltageType":"AC"}`, outlet)),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic power outlet unavailable"}}`),
		redundant: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","VoltageType":null,
			"Status":{"Health":"Warning"}}`, redundant)),
	}}
	owner, err := schemas.GetChassis(f, rack)
	if err != nil || !slices.Equal(f.calls, []string{rack}) {
		t.Fatalf("unexpected owner or implicit power read: %+v %v %v", owner, err, f.calls)
	}
	unit, err := owner.PowerDistribution()
	if err != nil || unit == nil || unit.ODataID != distribution || unit.PowerCapacityVA == nil || *unit.PowerCapacityVA != 6000 ||
		!slices.Equal(f.calls, []string{rack, distribution}) {
		t.Fatalf("unexpected contained unit or nested GET: %+v %v %v", unit, err, f.calls)
	}
	items, err := owner.PowerOutlets()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != outlet || items[0].VoltageType != "AC" ||
		items[1].ODataID != redundant || items[0].ID != items[1].ID || items[1].VoltageType != "" ||
		items[1].Status.Health != "Warning" {
		t.Fatalf("unexpected supplying outlet order, identity or 404: %+v %v", items, err)
	}
	got := slices.Clone(f.calls[2:])
	want := []string{outlet, missing, redundant}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected parent, deprecated or nested GET: %v", f.calls)
	}
}

func TestChassisPowerLinksDoNotFallBack(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, `{
			"PoweredByParent":true,"PowerDistribution":{"@odata.id":"/redfish/v1/PowerEquipment/RackPDUs/0"},
			"Links":{"ContainedBy":{"@odata.id":"/redfish/v1/Chassis/parent"},"PoweredBy":[{"@odata.id":"/redfish/v1/Chassis/old"}]}
		}`),
	}}
	owner, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	unit, unitErr := owner.PowerDistribution()
	outlets, outletErr := owner.PowerOutlets()
	if unit != nil || unitErr != nil || len(outlets) != 0 || outletErr != nil || !slices.Equal(f.calls, []string{rack}) {
		t.Fatalf("unexpected inferred equipment or request: %+v %v %+v %v %v", unit, unitErr, outlets, outletErr, f.calls)
	}
}
