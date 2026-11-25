package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageControllerReportsNVMeQueuesWithoutConvertingIndex(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":{"ControllerType":"IO","NVMeVersion":"2.0c",
			"AllocatedSubmissionQueues":8,"AllocatedCompletionQueues":0,"MaxQueueSize":63},
			"Links":{"Volumes":[{"@odata.id":"`+uri+`/unrequested-attachment"}]}}`),
	}}
	controller, err := schemas.GetStorageController(f, uri)
	if err != nil || controller == nil {
		t.Fatalf("unexpected controller: %+v %v", controller, err)
	}
	row := controller.NVMeControllerProperties
	if row.ControllerType != "IO" || row.NVMeVersion != "2.0c" || row.AllocatedSubmissionQueues == nil ||
		*row.AllocatedSubmissionQueues != 8 || row.AllocatedCompletionQueues == nil || *row.AllocatedCompletionQueues != 0 ||
		row.MaxQueueSize == nil || *row.MaxQueueSize != 63 || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected controller queue report or side request: %+v %v", row, f.calls)
	}
}

func TestStorageControllerDoesNotInferNVMeQueueProperties(t *testing.T) {
	const missing = "/redfish/v1/Systems/node/Storage/array/Controllers/0"
	const unset = "/redfish/v1/Systems/node/Storage/array/Controllers/1"
	const partial = "/redfish/v1/Systems/node/Storage/array/Controllers/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"SupportedControllerProtocols":["PCIe"],"MaxQueueSize":255}`),
		unset:   driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":null}`),
		partial: driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":{"ControllerType":"VendorController",
			"AllocatedSubmissionQueues":null,"MaxQueueSize":null}}`),
	}}
	for _, uri := range []string{missing, unset, partial} {
		controller, err := schemas.GetStorageController(f, uri)
		if err != nil || controller == nil {
			t.Fatalf("unexpected controller record for %s: %+v %v", uri, controller, err)
		}
		got := controller.NVMeControllerProperties
		if got.AllocatedCompletionQueues != nil || got.AllocatedSubmissionQueues != nil ||
			got.MaxQueueSize != nil || got.NVMeVersion != "" ||
			uri == partial && got.ControllerType != "VendorController" ||
			uri != partial && got.ControllerType != "" {
			t.Fatalf("unexpected inferred queue observations for %s: %+v", uri, got)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset, partial}) {
		t.Fatalf("unexpected requests: %v", f.calls)
	}
}
