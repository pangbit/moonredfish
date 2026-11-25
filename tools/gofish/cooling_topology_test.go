package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDeclaredCoolingUnitContainment(t *testing.T) {
	const rack, bay, outside = "/redfish/v1/Chassis/rack", "/redfish/v1/Chassis/bay", "/redfish/v1/Chassis/outside"
	const unit, unavailable = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B", "/redfish/v1/ThermalEquipment/plant/LiquidModules/unavailable"
	unitBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"B","EquipmentType":"CDU","Links":{"Chassis":[{"@odata.id":%q},{"@odata.id":%q}]}}`, unit, bay, outside)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"rack",
			"Links":{"CoolingUnits":[{"@odata.id":%q},{"@odata.id":%q}],
			"CooledBy":[{"@odata.id":"/redfish/v1/Chassis/rack/Fans/0"}]}}`, unit, unavailable)),
		bay:         driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"bay","Links":{"CoolingUnits":[{"@odata.id":%q}]}}`, unit)),
		unit:        driveVolumeReply(http.StatusOK, unitBody),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		outside:     driveVolumeReply(http.StatusNotFound, `{}`),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(f.calls, []string{rack}) {
		t.Fatalf("chassis read automatically followed a relationship: %v", f.calls)
	}
	units, err := chassis.CoolingUnits()
	var unitFailures *schemas.CollectionError
	if !errors.As(err, &unitFailures) || len(unitFailures.Failures) != 1 ||
		status(unitFailures.Failures[unavailable]) != http.StatusNotFound ||
		len(units) != 1 || units[0].ODataID != unit || units[0].EquipmentType != "CDU" {
		t.Fatalf("unexpected declared cooling unit list: %+v %v", units, err)
	}
	containers, err := units[0].Chassis()
	var chassisFailures *schemas.CollectionError
	if !errors.As(err, &chassisFailures) || len(chassisFailures.Failures) != 1 ||
		status(chassisFailures.Failures[outside]) != http.StatusNotFound ||
		len(containers) != 1 || containers[0].ID != "bay" {
		t.Fatalf("unexpected independently declared containers: %+v %v", containers, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{rack, unit, unavailable, bay, outside}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
