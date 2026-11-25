package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerDistributionDeclaredOutletInventory(t *testing.T) {
	const owner = "/redfish/v1/PowerEquipment/site/Rack/B"
	const outlets = owner + "/Receptacles"
	const next = outlets + "?$skiptoken=second"
	const b, missing, a = outlets + "/B", outlets + "/unavailable", outlets + "/A"
	aBody := `{"Id":"A","OutletType":"VendorReceptacle","RatedCurrentAmps":null,"Voltage":{"Reading":230}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Outlets":{"@odata.id":%q},"OutletGroups":{"@odata.id":%q},"Branches":{"@odata.id":%q}}`, outlets, owner+"/OutletGroups", owner+"/Branches")),
		outlets: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, missing, next)),
		next:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","OutletType":"IEC_60320_C13","VoltageType":"AC","NominalVoltage":"AC230V","PhaseWiringType":"OnePhase3Wire",
			"RatedCurrentAmps":9.5,"Status":{"Health":"Warning"},
			"CurrentAmps":{"Reading":2.5,"DataSourceUri":"/redfish/v1/PowerEquipment/Sensors/ignored"},
			"Links":{"BranchCircuit":{"@odata.id":%q}},
			"Actions":{"#Outlet.PowerControl":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}
		}`, owner+"/Branches/A")),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		a:       driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	unit, err := schemas.GetPowerDistribution(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := unit.Outlets()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected paginated outlets or failed member: %+v %v", items, err)
	}
	first, last := items[0], items[1]
	if first.OutletType != "IEC_60320_C13" || first.VoltageType != "AC" || first.NominalVoltage != "AC230V" ||
		first.PhaseWiringType != "OnePhase3Wire" || first.RatedCurrentAmps == nil || *first.RatedCurrentAmps != 9.5 ||
		first.Status.Health != "Warning" || last.OutletType != "VendorReceptacle" ||
		last.NominalVoltage != "" || last.RatedCurrentAmps != nil {
		t.Fatalf("unexpected outlet identity or rating: %+v %+v", first, last)
	}
	direct, err := schemas.GetOutlet(f, a)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("unexpected direct outlet: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, outlets, next, b, missing, a, a}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected group, circuit, sensor or control request: %v", f.calls)
	}
}
