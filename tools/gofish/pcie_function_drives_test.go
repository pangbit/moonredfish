package main

import (
	"errors"
	"fmt"
	"net/http"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPCIeFunctionDrives(t *testing.T) {
	const system = "/redfish/v1/Systems/node"
	const device = "/redfish/v1/Chassis/rack/PCIeDevices/card"
	const functions = device + "/PCIeFunctions"
	const function = functions + "/0"
	const bay = "/redfish/v1/Chassis/rack/Drives/"
	const first, missing, last = bay + "disk1", bay + "unavailable", bay + "disk0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		system:    driveVolumeReply(200, fmt.Sprintf(`{"Id":"node","PCIeDevices":[{"@odata.id":%q}]}`, device)),
		device:    driveVolumeReply(200, fmt.Sprintf(`{"Id":"card","PCIeFunctions":{"@odata.id":%q}}`, functions)),
		functions: driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, function)),
		function:  driveVolumeReply(200, fmt.Sprintf(`{"Id":"0","Links":{"Drives":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}}`, first, missing, last)),
		first:     driveVolumeReply(200, `{"Id":"disk1","CapacityBytes":1073741824,"BlockSizeBytes":4096}`),
		missing:   driveVolumeReply(404, `{}`),
		last:      driveVolumeReply(200, `{"Id":"disk0","CapacityBytes":536870912,"BlockSizeBytes":512}`),
	}}
	host, err := schemas.GetComputerSystem(f, system)
	if err != nil {
		t.Fatal(err)
	}
	devices, err := host.PCIeDevices()
	if err != nil || len(devices) != 1 || devices[0].ID != "card" {
		t.Fatalf("devices: %v, %v", devices, err)
	}
	funcs, err := devices[0].PCIeFunctions()
	if err != nil || len(funcs) != 1 || funcs[0].ID != "0" {
		t.Fatalf("functions: %v, %v", funcs, err)
	}
	drives, err := funcs[0].Drives()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one drive URI with HTTP 404, got %v", err)
	}
	if len(drives) != 2 {
		t.Fatalf("expected two readable drives, got %d", len(drives))
	}
	for i, want := range []struct {
		id    string
		size  int
		block int
	}{{"disk1", 1073741824, 4096}, {"disk0", 536870912, 512}} {
		d := drives[i]
		if d.ID != want.id || d.CapacityBytes == nil || *d.CapacityBytes != want.size || d.BlockSizeBytes == nil || *d.BlockSizeBytes != want.block {
			t.Fatalf("unexpected disk inventory at index %d", i)
		}
	}
}
