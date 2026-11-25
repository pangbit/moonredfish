package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceThermalEquipmentSummary(t *testing.T) {
	const equipment = "/redfish/v1/ThermalEquipment/plant"
	const loops = equipment + "/CoolingLoops"
	payload := fmt.Sprintf(`{
	  "Id":"plant","Status":{"Health":"OK","HealthRollup":"Warning"},"CoolingLoops":{"@odata.id":%q},
	  "CoolingLoopRedundancy":[
	    {"GroupName":"Liquid Loop A","Status":{"Health":"Warning"},
	     "RedundancyGroup":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]},
	    {"GroupName":"Not yet reported","RedundancyGroup":null}
	  ]
	}`, loops, loops+"/B", loops+"/unreported", loops+"/A")
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalEquipment":{"@odata.id":%q}}`, equipment)),
		equipment:                  driveVolumeReply(http.StatusOK, payload, payload),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	summary, err := root.ThermalEquipment()
	if err != nil || summary == nil || summary.Status.Health != "OK" ||
		summary.Status.HealthRollup != "Warning" || len(summary.CoolingLoopRedundancy) != 2 {
		t.Fatalf("unexpected reported summary: %+v %v", summary, err)
	}
	first, second := summary.CoolingLoopRedundancy[0], summary.CoolingLoopRedundancy[1]
	if first.GroupName != "Liquid Loop A" || first.Status.Health != "Warning" ||
		second.GroupName != "Not yet reported" {
		t.Fatalf("unexpected declared groups: %+v %+v", first, second)
	}
	direct, err := schemas.GetThermalEquipment(f, equipment)
	if err != nil || direct == nil || direct.ID != summary.ID {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, equipment, equipment}) {
		t.Fatalf("unexpected cooling loop reads: %v", f.calls)
	}
}
