package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageControllerReportsIndependentCapabilities(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"SupportedControllerProtocols":["PCIe","VendorHost"],
			"SupportedDeviceProtocols":["SAS","SATA"],
			"SupportedRAIDTypes":["RAID1",null,"","RAID5","RAID1"],
			"Links":{"Drives":[{"@odata.id":"`+uri+`/unrequested-drive"}]}}`),
	}}
	controller, err := schemas.GetStorageController(f, uri)
	if err != nil || controller == nil ||
		!slices.Equal(controller.SupportedControllerProtocols, []schemas.Protocol{"PCIe", "VendorHost"}) ||
		!slices.Equal(controller.SupportedDeviceProtocols, []schemas.Protocol{"SAS", "SATA"}) ||
		!slices.Equal(controller.SupportedRAIDTypes, []schemas.RAIDType{"RAID1", "", "", "RAID5", "RAID1"}) ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected capability observations or side request: %+v %v %v", controller, err, f.calls)
	}
}

func TestStorageControllerCapabilitiesAreNotInferred(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"SupportedControllerProtocols":[],"SupportedDeviceProtocols":null,
			"RAIDType":"RAID1","StorageControllers":[{"SupportedRAIDTypes":["RAID5"]}]}`),
	}}
	controller, err := schemas.GetStorageController(f, uri)
	if err != nil || controller == nil || controller.SupportedControllerProtocols == nil ||
		len(controller.SupportedControllerProtocols) != 0 || controller.SupportedDeviceProtocols != nil ||
		controller.SupportedRAIDTypes != nil || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected inferred capability or side request: %+v %v %v", controller, err, f.calls)
	}
}
