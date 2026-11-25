package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCoolantConnectorDeclaredPeers(t *testing.T) {
	const port = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Supply/0"
	const rack, missing = "/redfish/v1/Chassis/rack", "/redfish/v1/Chassis/unavailable"
	const cooling = "/redfish/v1/ThermalEquipment/plant/CoolingLoops/B"
	const distribution = "/redfish/v1/ThermalEquipment/plant/LiquidModules/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		port: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"0","CoolingLoopName":"Operator label only","CoolingManagerURI":"https://cooling-manager.example.invalid",
			"Links":{"ConnectedChassis":[{"@odata.id":%q},{"@odata.id":%q}],"ConnectedCoolingLoop":{"@odata.id":%q},"ConnectedCoolingUnit":{"@odata.id":%q}}
		}`, rack, missing, cooling, distribution)),
		rack:         driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"rack","Links":{"CoolingUnits":[{"@odata.id":%q}]}}`, distribution)),
		missing:      driveVolumeReply(http.StatusNotFound, `{}`),
		cooling:      driveVolumeReply(http.StatusOK, `{"Id":"B","CoolingLoopType":"TCS","PrimaryCoolantConnectors":{"@odata.id":"/redfish/v1/ThermalEquipment/plant/CoolingLoops/B/Connectors"}}`),
		distribution: driveVolumeReply(http.StatusOK, `{"Id":"A","EquipmentType":"CDU","Pumps":{"@odata.id":"/redfish/v1/ThermalEquipment/plant/LiquidModules/A/PumpRack"}}`),
	}}
	connector, err := schemas.GetCoolantConnector(f, port)
	if err != nil || connector == nil || !slices.Equal(f.calls, []string{port}) {
		t.Fatalf("connector read unexpectedly requested a peer: %+v %v %v", connector, err, f.calls)
	}
	chassis, err := connector.ConnectedChassis()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 ||
		status(partial.Failures[missing]) != http.StatusNotFound || len(chassis) != 1 || chassis[0].ID != "rack" {
		t.Fatalf("unexpected declared peer chassis or failure: %+v %v", chassis, err)
	}
	loop, err := connector.ConnectedCoolingLoop()
	if err != nil || loop == nil || loop.ID != "B" || loop.CoolingLoopType != "TCS" {
		t.Fatalf("unexpected declared cooling loop: %+v %v", loop, err)
	}
	unit, err := connector.ConnectedCoolingUnit()
	if err != nil || unit == nil || unit.ID != "A" || unit.EquipmentType != "CDU" {
		t.Fatalf("unexpected declared cooling unit: %+v %v", unit, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{port, rack, missing, cooling, distribution}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
