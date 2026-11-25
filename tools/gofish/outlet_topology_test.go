package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestExplicitCircuitOutletTopology(t *testing.T) {
	const owner = "/redfish/v1/PowerEquipment/site/Rack/B"
	const circuit, branch = owner + "/BranchOutputs/B", owner + "/BranchOutputs/A"
	const outlet, missing = owner + "/Receptacles/A", owner + "/Receptacles/unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		circuit: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","CircuitType":"Branch","Links":{"Outlets":[{"@odata.id":%q},{"@odata.id":%q}],
			"OutletGroups":[{"@odata.id":"/redfish/v1/PowerEquipment/OutletGroups/ignored"}]}
		}`, outlet, missing)),
		outlet: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"A","OutletType":"IEC_60320_C13","Links":{"BranchCircuit":{"@odata.id":%q},
			"DistributionCircuits":[{"@odata.id":"/redfish/v1/PowerEquipment/Circuits/ignored"}]}
		}`, branch)),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		branch: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"A","@odata.id":%q,"CircuitType":"Branch","NominalVoltage":"AC230V",
			"Links":{"Outlets":[{"@odata.id":%q}]}
		}`, branch, outlet)),
	}}
	input, err := schemas.GetCircuit(f, circuit)
	if err != nil || !slices.Equal(f.calls, []string{circuit}) {
		t.Fatalf("unexpected reads from direct circuit: %v %v", err, f.calls)
	}
	outlets, err := input.Outlets()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(outlets) != 1 || outlets[0].ID != "A" || outlets[0].OutletType != "IEC_60320_C13" {
		t.Fatalf("unexpected explicit circuit outlets: %+v %v", outlets, err)
	}
	parent, err := outlets[0].BranchCircuit()
	if err != nil || parent == nil || parent.ODataID != branch || parent.NominalVoltage != "AC230V" {
		t.Fatalf("unexpected separately declared branch: %+v %v", parent, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{circuit, outlet, missing, branch}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected recursive or unrelated GETs: %v", f.calls)
	}
}
