package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPCIeDeviceDeclaredRemotePorts(t *testing.T) {
	const device = "/redfish/v1/Chassis/rack/PCIeDevices/card"
	const first = "/redfish/v1/Fabrics/pcie/Switches/B/Ports/0"
	const unavailable = "/redfish/v1/Fabrics/pcie/Switches/B/Ports/unavailable"
	const last = "/redfish/v1/Fabrics/pcie/Switches/A/Ports/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		device: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"PCIeFunctions":{"@odata.id":%q},"Links":{
				"ConnectedPCIePorts":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
				"Switch":{"@odata.id":"/redfish/v1/Fabrics/pcie/Switches/B"},
				"Chassis":[{"@odata.id":"/redfish/v1/Chassis/rack"}]
			}
		}`, device+"/PCIeFunctions", first, unavailable, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"0","LinkStatus":"LinkUp","CurrentSpeedGbps":32,"Metrics":{"@odata.id":%q}
		}`, first, first+"/Telemetry")),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		last: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"0","LinkStatus":"LinkDown","CurrentSpeedGbps":null
		}`, last)),
	}}
	owner, err := schemas.GetPCIeDevice(f, device)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.ConnectedPCIePorts()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[1].ODataID != last || items[0].ID != items[1].ID {
		t.Fatalf("unexpected remote-port links or failure: %+v %v", items, err)
	}
	if items[0].LinkStatus != "LinkUp" || items[0].CurrentSpeedGbps == nil || *items[0].CurrentSpeedGbps != 32 ||
		items[1].LinkStatus != "LinkDown" || items[1].CurrentSpeedGbps != nil {
		t.Fatalf("unexpected port speed/state: %+v", items)
	}
	actual := slices.Clone(f.calls)
	expected := []string{device, first, unavailable, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected switch, fabric, function or metrics request: %v", f.calls)
	}
}

func TestPCIeDeviceNoRemotePortFallback(t *testing.T) {
	const device = "/redfish/v1/Chassis/rack/PCIeDevices/card"
	for _, body := range []string{
		`{"ConnectedPCIePorts":[{"@odata.id":"/redfish/v1/Fabrics/pcie/Switches/B/Ports/0"}],
		  "Links":{"Switch":{"@odata.id":"/redfish/v1/Fabrics/pcie/Switches/B"}}}`,
		`{"Links":{"ConnectedPCIePorts":null}}`,
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			device: driveVolumeReply(http.StatusOK, body),
		}}
		owner, err := schemas.GetPCIeDevice(f, device)
		if err != nil {
			t.Fatal(err)
		}
		items, err := owner.ConnectedPCIePorts()
		if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{device}) {
			t.Fatalf("unexpected fallback to a different link: %+v %v %v", items, err, f.calls)
		}
	}
}
