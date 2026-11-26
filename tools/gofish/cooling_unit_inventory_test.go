package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedCoolingUnitAssetLocation(t *testing.T) {
	const uri = "/redfish/v1/ThermalEquipment/CDUs/U1"
	f := savedComputeFixture(t, "power-cooling-locations")
	unit, err := schemas.GetCoolingUnit(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if unit.ProductionDate != "2024-03-14T06:07:08.1250-03:30" || unit.Version != "0004-Rev.B" ||
		unit.FirmwareVersion != "FW-2.8" || unit.UserLabel != "CDU 07" || unit.Name != "Demo cooling unit" {
		t.Fatal("unexpected manufacture date, hardware or firmware version, label or name on the saved CDU")
	}
	if unit.AssetTag != "00047" || unit.Location.PartLocation.ServiceLabel != "CDU-04" ||
		unit.Location.PartLocationContext != "Module bay B" {
		t.Fatal("unit asset tag or service location differs from the saved unit")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestThermalEquipmentCoolingUnitCategories(t *testing.T) {
	const equipment = "/redfish/v1/ThermalEquipment/plant"
	const cdus, hx, immersion, rpus = equipment + "/LiquidModules", equipment + "/AirRejectors", equipment + "/Tanks", equipment + "/ReservoirPumps"
	const next = cdus + "?$skiptoken=second"
	const first, absent, last = cdus + "/B", cdus + "/unavailable", cdus + "/A"
	const exchanger, tank, pump = hx + "/B", immersion + "/0", rpus + "/0"
	capacity := int64(9007199254740993)
	if strconv.IntSize < 64 {
		capacity = 24000
	}
	hxBody := `{"Id":"B","EquipmentType":"HeatExchanger","CoolingCapacityWatts":8000}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalEquipment":{"@odata.id":%q}}`, equipment)),
		equipment:                  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"CDUs":{"@odata.id":%q},"HeatExchangers":{"@odata.id":%q},"ImmersionUnits":{"@odata.id":%q},"RPUs":{"@odata.id":%q}}`, cdus, hx, immersion, rpus)),
		cdus:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, absent, next)),
		next:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		hx:                         driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, exchanger)),
		immersion:                  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, tank)),
		rpus:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, pump)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","EquipmentType":"CDU","Manufacturer":"Demo Cooling","Model":"CDU-2","PartNumber":"DEMO-CDU","SerialNumber":"DEMO-CDU-2","FirmwareVersion":"1.4.0",
		  "CoolingCapacityWatts":%d,"RatedThermalLossToAirWatts":125,"Status":{"Health":"OK"},
		  "Filters":{"@odata.id":"/redfish/v1/Filters/ignored"},"Actions":{"#CoolingUnit.SetMode":{"target":"/redfish/v1/Actions/ignored"}}
		  }`, capacity)),
		absent:    driveVolumeReply(http.StatusNotFound, `{}`),
		last:      driveVolumeReply(http.StatusOK, `{"Id":"A","CoolingCapacityWatts":0,"RatedThermalLossToAirWatts":null}`),
		exchanger: driveVolumeReply(http.StatusOK, hxBody, hxBody),
		tank:      driveVolumeReply(http.StatusOK, `{"Id":"0","EquipmentType":"ImmersionUnit"}`),
		pump:      driveVolumeReply(http.StatusOK, `{"Id":"0","Status":{"Health":"Warning"}}`),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	owner, err := root.ThermalEquipment()
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.CDUs()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound {
		t.Fatalf("expected only the unavailable unit by URI: %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected CDU service order: %+v", items)
	}
	b, a := items[0], items[1]
	if b.EquipmentType != "CDU" || b.Manufacturer != "Demo Cooling" ||
		b.Model != "CDU-2" || b.PartNumber != "DEMO-CDU" || b.SerialNumber != "DEMO-CDU-2" || b.FirmwareVersion != "1.4.0" ||
		b.CoolingCapacityWatts == nil || int64(*b.CoolingCapacityWatts) != capacity ||
		b.RatedThermalLossToAirWatts == nil || *b.RatedThermalLossToAirWatts != 125 || b.Status.Health != "OK" ||
		a.CoolingCapacityWatts == nil || *a.CoolingCapacityWatts != 0 || a.RatedThermalLossToAirWatts != nil {
		t.Fatalf("unexpected inventory and rating fields: %+v %+v", b, a)
	}
	firstReads := slices.Clone(f.calls)
	actual := slices.Clone(firstReads)
	expected := []string{schemas.DefaultServiceRoot, equipment, cdus, next, first, absent, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected cross-category or subresource requests: %v", firstReads)
	}
	for _, category := range []struct {
		list func() ([]*schemas.CoolingUnit, error)
		kind schemas.CoolingEquipmentType
	}{
		{owner.HeatExchangers, "HeatExchanger"},
		{owner.ImmersionUnits, "ImmersionUnit"},
		{owner.RPUs, ""},
	} {
		units, err := category.list()
		if err != nil || len(units) != 1 || units[0].EquipmentType != category.kind {
			t.Fatalf("unexpected category result: %+v %v", units, err)
		}
	}
	direct, err := schemas.GetCoolingUnit(f, exchanger)
	if err != nil || direct == nil || direct.CoolingCapacityWatts == nil || *direct.CoolingCapacityWatts != 8000 {
		t.Fatalf("unexpected direct unit: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls[len(firstReads):], []string{hx, exchanger, immersion, tank, rpus, pump, exchanger}) {
		t.Fatalf("unexpected independent category reads: %v", f.calls)
	}
}
