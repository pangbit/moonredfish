package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerDistributionDeclaredMainsAndBranches(t *testing.T) {
	const unit = "/redfish/v1/PowerEquipment/site/Rack/B"
	const mains, branches = unit + "/Inputs", unit + "/BranchOutputs"
	const next = mains + "?$skiptoken=second"
	const b, missing, a, branch = mains + "/B", mains + "/unavailable", mains + "/A", branches + "/B"
	branchBody := fmt.Sprintf(`{"Id":"B","@odata.id":%q,"CircuitType":"Branch","NominalVoltage":"AC230V","RatedCurrentAmps":0}`, branch)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		unit:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Mains":{"@odata.id":%q},"Branches":{"@odata.id":%q},"Feeders":{"@odata.id":%q},"Subfeeds":{"@odata.id":%q}}`, mains, branches, unit+"/Feeders", unit+"/Subfeeds")),
		mains: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, missing, next)),
		next:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","@odata.id":%q,"CircuitType":"Mains","NominalVoltage":"AC200To240V","NominalFrequencyHz":50,"RatedCurrentAmps":16.25,
			"Status":{"Health":"Warning"},"Voltage":{"Reading":209,"DataSourceUri":"/redfish/v1/PowerEquipment/Sensors/ignored"},
			"Actions":{"#Circuit.BreakerControl":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}
		}`, b)),
		missing:  driveVolumeReply(http.StatusNotFound, `{}`),
		a:        driveVolumeReply(http.StatusOK, `{"Id":"A","RatedCurrentAmps":null}`),
		branches: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, branch)),
		branch:   driveVolumeReply(http.StatusOK, branchBody, branchBody),
	}}
	pdu, err := schemas.GetPowerDistribution(f, unit)
	if err != nil {
		t.Fatal(err)
	}
	input, err := pdu.Mains()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(input) != 2 || input[0].ID != "B" || input[1].ID != "A" {
		t.Fatalf("unexpected mains collection items: %+v %v", input, err)
	}
	first, last := input[0], input[1]
	if first.CircuitType != "Mains" || first.NominalVoltage != "AC200To240V" ||
		first.NominalFrequencyHz == nil || *first.NominalFrequencyHz != 50 ||
		first.RatedCurrentAmps == nil || *first.RatedCurrentAmps != 16.25 || first.Status.Health != "Warning" ||
		last.CircuitType != "" || last.RatedCurrentAmps != nil {
		t.Fatalf("unexpected reported mains identity and ratings: %+v %+v", first, last)
	}
	output, err := pdu.Branches()
	if err != nil || len(output) != 1 || output[0].ODataID != branch || output[0].ID != first.ID ||
		output[0].CircuitType != "Branch" || output[0].NominalVoltage != "AC230V" ||
		output[0].RatedCurrentAmps == nil || *output[0].RatedCurrentAmps != 0 {
		t.Fatalf("unexpected independent branch: %+v %v", output, err)
	}
	direct, err := schemas.GetCircuit(f, branch)
	if err != nil || direct == nil || direct.CircuitType != "Branch" {
		t.Fatalf("unexpected direct circuit metadata: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{unit, mains, next, b, missing, a, branches, branch, branch}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected requests including another circuit family, sensor or control: %v", f.calls)
	}
}
