package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerDistributionDeclaredRedundancy(t *testing.T) {
	const path = "/redfish/v1/PowerEquipment/site/Rack/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		path: driveVolumeReply(http.StatusOK, `{
			"Id":"B","Status":{"Health":"OK"},
			"MainsRedundancy":{"GroupName":"Input pair","Status":{"Health":"Warning"},"RedundancyGroup":[
				{"@odata.id":"/redfish/v1/PowerEquipment/site/Rack/B/Inputs/A"},
				{"@odata.id":"/redfish/v1/PowerEquipment/site/Rack/B/Inputs/B"}]},
			"PowerDistributionRedundancy":[{"GroupName":"Backup unit","Status":{"Health":"OK"},"RedundancyGroup":[
				{"@odata.id":"/redfish/v1/PowerEquipment/site/Rack/B"},
				{"@odata.id":"/redfish/v1/PowerEquipment/site/Rack/A"}]},
				{"GroupName":"Secondary pair","RedundancyGroup":[]}],
			"PowerSupplyRedundancy":[{"GroupName":"Not a substitute"}]
		}`),
	}}
	pdu, err := schemas.GetPowerDistribution(f, path)
	if err != nil || pdu == nil || pdu.Status.Health != "OK" ||
		pdu.MainsRedundancy.GroupName != "Input pair" || pdu.MainsRedundancy.Status.Health != "Warning" ||
		len(pdu.PowerDistributionRedundancy) != 2 || pdu.PowerDistributionRedundancy[0].GroupName != "Backup unit" ||
		pdu.PowerDistributionRedundancy[0].Status.Health != "OK" ||
		pdu.PowerDistributionRedundancy[1].GroupName != "Secondary pair" ||
		pdu.PowerDistributionRedundancy[1].Status.Health != "" ||
		len(pdu.PowerSupplyRedundancy) != 1 || pdu.PowerSupplyRedundancy[0].GroupName != "Not a substitute" {
		t.Fatalf("unexpected declared group data: %+v %v", pdu, err)
	}
	if !slices.Equal(f.calls, []string{path}) {
		t.Fatalf("unexpected redundancy member or action request: %v", f.calls)
	}
}
