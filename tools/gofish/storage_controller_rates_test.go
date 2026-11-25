package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageControllerReportsIndependentResourceRates(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"ControllerRates":{"ConsistencyCheckRatePercent":0,
			"RebuildRatePercent":35,"TransformationRatePercent":null},
			"Links":{"Volumes":[{"@odata.id":"`+uri+`/unrequested-volume"}]}}`),
	}}
	controller, err := schemas.GetStorageController(f, uri)
	if err != nil || controller == nil {
		t.Fatalf("unexpected controller: %+v %v", controller, err)
	}
	row := controller.ControllerRates
	if row.ConsistencyCheckRatePercent == nil || *row.ConsistencyCheckRatePercent != 0 ||
		row.RebuildRatePercent == nil || *row.RebuildRatePercent != 35 || row.TransformationRatePercent != nil ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected rate observations or side request: %+v %v", row, f.calls)
	}
}

func TestStorageControllerDoesNotInferResourceRates(t *testing.T) {
	const missing = "/redfish/v1/Systems/node/Storage/array/Controllers/0"
	const unset = "/redfish/v1/Systems/node/Storage/array/Controllers/1"
	const partial = "/redfish/v1/Systems/node/Storage/array/Controllers/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"RebuildRatePercent":70,"Operations":[{"Operation":"Rebuild","PercentageComplete":61}]}`),
		unset:   driveVolumeReply(http.StatusOK, `{"ControllerRates":null}`),
		partial: driveVolumeReply(http.StatusOK, `{"ControllerRates":{"TransformationRatePercent":15}}`),
	}}
	for _, uri := range []string{missing, unset} {
		controller, err := schemas.GetStorageController(f, uri)
		if err != nil || controller == nil || controller.ControllerRates.ConsistencyCheckRatePercent != nil ||
			controller.ControllerRates.RebuildRatePercent != nil || controller.ControllerRates.TransformationRatePercent != nil {
			t.Fatalf("unexpected inferred rate for %s: %+v %v", uri, controller, err)
		}
	}
	controller, err := schemas.GetStorageController(f, partial)
	if err != nil || controller == nil || controller.ControllerRates.ConsistencyCheckRatePercent != nil ||
		controller.ControllerRates.RebuildRatePercent != nil || controller.ControllerRates.TransformationRatePercent == nil ||
		*controller.ControllerRates.TransformationRatePercent != 15 ||
		!slices.Equal(f.calls, []string{missing, unset, partial}) {
		t.Fatalf("unexpected partial rates or requests: %+v %v %v", controller, err, f.calls)
	}
}
