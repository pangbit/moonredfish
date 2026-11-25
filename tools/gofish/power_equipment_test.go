package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceRootPowerEquipmentSummary(t *testing.T) {
	const equipment = "/redfish/v1/PowerEquipment/site"
	body := fmt.Sprintf(`{
		"Id":"site","Status":{"Health":"OK","HealthRollup":"Warning"},
		"ElectricalBuses":{"@odata.id":%q},"FloorPDUs":{"@odata.id":%q},"PowerShelves":{"@odata.id":%q},
		"RackPDUs":{"@odata.id":%q},"Switchgear":{"@odata.id":%q},"TransferSwitches":{"@odata.id":%q},
		"Links":{"ManagedBy":[{"@odata.id":"/redfish/v1/Managers/demo"}]}
	}`, equipment+"/Buses", equipment+"/Floor", equipment+"/Shelves", equipment+"/Rack", equipment+"/Switches", equipment+"/Transfer")
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PowerEquipment":{"@odata.id":%q}}`, equipment)),
		equipment:                  driveVolumeReply(http.StatusOK, body, body),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	summary, err := root.PowerEquipment()
	if err != nil || summary == nil || summary.ID != "site" ||
		summary.Status.Health != "OK" || summary.Status.HealthRollup != "Warning" {
		t.Fatalf("unexpected reported equipment status: %+v %v", summary, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, equipment}) {
		t.Fatalf("summary unexpectedly fetched equipment or a manager: %v", f.calls)
	}
	direct, err := schemas.GetPowerEquipment(f, equipment)
	if err != nil || direct == nil || direct.ID != summary.ID {
		t.Fatalf("unexpected direct equipment summary: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, equipment, equipment}) {
		t.Fatalf("unexpected device or management requests: %v", f.calls)
	}
}
