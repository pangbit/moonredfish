package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageControllerReportsNVMeANAWithoutReadingVolumes(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
	const volume = "/redfish/v1/Systems/node/Storage/array/Volumes/declared"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":{"ANACharacteristics":[
			{"AccessState":"Optimized","Volume":{"@odata.id":"`+volume+`"}},null,
			{"AccessState":"VendorState","Volume":{"@odata.id":"`+volume+`"}}]}}`),
	}}
	controller, err := schemas.GetStorageController(f, uri)
	if err != nil || controller == nil {
		t.Fatalf("unexpected controller: %+v %v", controller, err)
	}
	rows := controller.NVMeControllerProperties.ANACharacteristics
	if len(rows) != 3 || rows[0].AccessState != "Optimized" || rows[1].AccessState != "" ||
		rows[2].AccessState != "VendorState" || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected ANA observations or volume request: %+v %v", rows, f.calls)
	}
}

func TestStorageControllerNVMeANADoesNotInferRows(t *testing.T) {
	const missing = "/redfish/v1/Systems/node/Storage/array/Controllers/0"
	const unset = "/redfish/v1/Systems/node/Storage/array/Controllers/1"
	const supplied = "/redfish/v1/Systems/node/Storage/array/Controllers/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing:  driveVolumeReply(http.StatusOK, `{"ANACharacteristics":[{"AccessState":"Optimized"}]}`),
		unset:    driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":{"ANACharacteristics":null}}`),
		supplied: driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":{"ANACharacteristics":[{"AccessState":null},{}]}}`),
	}}
	for _, uri := range []string{missing, unset} {
		controller, err := schemas.GetStorageController(f, uri)
		if err != nil || controller == nil || controller.NVMeControllerProperties.ANACharacteristics != nil {
			t.Fatalf("unexpected inferred ANA rows for %s: %+v %v", uri, controller, err)
		}
	}
	controller, err := schemas.GetStorageController(f, supplied)
	if err != nil || controller == nil {
		t.Fatalf("unexpected supplied controller: %+v %v", controller, err)
	}
	got := controller.NVMeControllerProperties.ANACharacteristics
	if len(got) != 2 || got[0].AccessState != "" || got[1].AccessState != "" ||
		!slices.Equal(f.calls, []string{missing, unset, supplied}) {
		t.Fatalf("unexpected inferred state or requests: %+v %v", got, f.calls)
	}
}
