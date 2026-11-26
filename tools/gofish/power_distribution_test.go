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

func TestSavedPDUAssetLocations(t *testing.T) {
	const rack = "/redfish/v1/PowerEquipment/RackPDUs/R1"
	const floor = "/redfish/v1/PowerEquipment/FloorPDUs/R1"
	f := savedComputeFixture(t, "power-cooling-locations")
	a, err := schemas.GetPowerDistribution(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	b, err := schemas.GetPowerDistribution(f, floor)
	if err != nil {
		t.Fatal(err)
	}
	if a.AssetTag != "00042" || a.Location.PartLocation.ServiceLabel != "PDU-A" ||
		a.Location.PartLocationContext != "Mount A" || a.Location.PartLocation.LocationOrdinalValue == nil ||
		*a.Location.PartLocation.LocationOrdinalValue != 0 || a.Location.Placement.RackOffset == nil ||
		*a.Location.Placement.RackOffset != 4 || a.Location.Placement.RackOffsetUnits != "EIA_310" {
		t.Fatal("unexpected rack unit identity or placement")
	}
	if b.AssetTag != "00017" || b.Location.PartLocation.ServiceLabel != "PDU-B" ||
		b.Location.Placement.RackOffset == nil || *b.Location.Placement.RackOffset != 0 ||
		b.Location.Placement.RackOffsetUnits != "" {
		t.Fatal("unexpected floor unit identity or placement")
	}
	if a.ProductionDate != "2024-06-18T07:08:09.120+05:45" || a.Version != "0007-B" || a.FirmwareVersion != "FW-4.2" {
		t.Fatal("unexpected rack production date, hardware version or firmware version")
	}
	if b.ProductionDate != "" || b.Version != "" || b.FirmwareVersion != "FW-8.0" {
		t.Fatal("unexpected floor production date, hardware version or firmware version")
	}
	if a.UserLabel != "Demo feed A" || a.UUID != "00000000-0000-4000-8000-000000000aA1" || b.UserLabel != "" || b.UUID != "" {
		t.Fatal("unexpected user label or UUID for the two saved PDUs")
	}
	// GoFish materializes zero when a present PartLocation omits the ordinal.
	if b.Location.PartLocation.LocationOrdinalValue == nil || *b.Location.PartLocation.LocationOrdinalValue != 0 {
		t.Fatal("unexpected GoFish behavior for the omitted floor unit ordinal")
	}
	if !slices.Equal(f.calls, []string{rack, floor}) {
		t.Fatalf("unexpected PDU reads: %v", f.calls)
	}
}

func TestDeclaredPDUInventories(t *testing.T) {
	const equipment = "/redfish/v1/PowerEquipment/site"
	const racks, floor = equipment + "/Rack", equipment + "/Floor"
	const next = racks + "?$skiptoken=second"
	const first, unavailable, last, other = racks + "/B", racks + "/unavailable", racks + "/A", floor + "/B"
	capacity := uint64(9007199254740993)
	if strconv.IntSize < 64 {
		capacity = 6000
	}
	floorBody := `{"Id":"B","EquipmentType":"FloorPDU","PowerCapacityVA":0}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PowerEquipment":{"@odata.id":%q}}`, equipment)),
		equipment:                  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"RackPDUs":{"@odata.id":%q},"FloorPDUs":{"@odata.id":%q},"PowerShelves":{"@odata.id":%q}}`, racks, floor, equipment+"/Shelves")),
		racks:                      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, unavailable, next)),
		next:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","EquipmentType":"RackPDU","PowerCapacityVA":%d,"Manufacturer":"Demo Power","Model":"Rack-6",
		  "PartNumber":"DEMO-PDU","SerialNumber":"DEMO-RACK-B","FirmwareVersion":"1.1","Status":{"Health":"Warning"},
		  "Metrics":{"@odata.id":"/redfish/v1/PowerEquipment/ignored-metrics"},"Outlets":{"@odata.id":"/redfish/v1/PowerEquipment/ignored-outlets"},
		  "Branches":{"@odata.id":"/redfish/v1/PowerEquipment/ignored-circuits"},
		  "Actions":{"#PowerDistribution.TransferControl":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}
		}`, capacity)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		last:        driveVolumeReply(http.StatusOK, `{"Id":"A","PowerCapacityVA":null}`),
		floor:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, other)),
		other:       driveVolumeReply(http.StatusOK, floorBody, floorBody),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	owner, err := root.PowerEquipment()
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.RackPDUs()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected rack PDU order or missing URI: %+v %v", items, err)
	}
	b, a := items[0], items[1]
	if b.EquipmentType != "RackPDU" || b.Manufacturer != "Demo Power" || b.Model != "Rack-6" ||
		b.PartNumber != "DEMO-PDU" || b.SerialNumber != "DEMO-RACK-B" || b.FirmwareVersion != "1.1" ||
		b.PowerCapacityVA == nil || uint64(*b.PowerCapacityVA) != capacity || b.Status.Health != "Warning" ||
		a.EquipmentType != "" || a.PowerCapacityVA != nil {
		t.Fatalf("unexpected reported rack PDU identity or capacity: %+v %+v", b, a)
	}
	fromFloor, err := owner.FloorPDUs()
	if err != nil || len(fromFloor) != 1 || fromFloor[0].ID != "B" || fromFloor[0].EquipmentType != "FloorPDU" ||
		fromFloor[0].PowerCapacityVA == nil || *fromFloor[0].PowerCapacityVA != 0 {
		t.Fatalf("unexpected separate floor PDUs: %+v %v", fromFloor, err)
	}
	direct, err := schemas.GetPowerDistribution(f, other)
	if err != nil || direct == nil || direct.EquipmentType != "FloorPDU" {
		t.Fatalf("unexpected direct PDU identity: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{schemas.DefaultServiceRoot, equipment, racks, next, first, unavailable, last, floor, other, other}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected reads including a different category, component or action: %v", f.calls)
	}
}
