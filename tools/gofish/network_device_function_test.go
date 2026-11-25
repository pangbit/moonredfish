package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestNetworkAdapterDeclaredFunctions(t *testing.T) {
	const adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
	const functions = adapter + "/Functions"
	const next = functions + "?cursor=second"
	const first, unavailable, last = functions + "/0", functions + "/unavailable", functions + "/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		adapter: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"NetworkDeviceFunctions":{"@odata.id":%q},"Ports":{"@odata.id":%q},"PCIeFunctions":{"@odata.id":%q}
		}`, functions, adapter+"/Ports", adapter+"/PCIeFunctions")),
		functions: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, unavailable, next)),
		next:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"0","NetDevFuncType":"Ethernet","NetDevFuncCapabilities":["Ethernet",null,"VendorTransport"],
			"DeviceEnabled":false,"VirtualFunctionsEnabled":true,"MaxVirtualFunctions":64,
			"Status":{"Health":"OK"},"Metrics":{"@odata.id":%q}
		}`, first, first+"/Telemetry")),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		last: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"1","NetDevFuncType":"VendorTransport","NetDevFuncCapabilities":[],
			"DeviceEnabled":null,"MaxVirtualFunctions":0
		}`, last)),
	}}
	nic, err := schemas.GetNetworkAdapter(f, adapter)
	if err != nil {
		t.Fatal(err)
	}
	items, err := nic.NetworkDeviceFunctions()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[1].ODataID != last {
		t.Fatalf("unexpected function order or failure URI: %+v %v", items, err)
	}
	a, b := items[0], items[1]
	if a.NetDevFuncType != "Ethernet" || b.NetDevFuncType != "VendorTransport" ||
		!slices.Equal(a.NetDevFuncCapabilities, []schemas.NetworkDeviceTechnology{"Ethernet", "", "VendorTransport"}) ||
		len(b.NetDevFuncCapabilities) != 0 || a.DeviceEnabled || !a.VirtualFunctionsEnabled || b.DeviceEnabled ||
		b.VirtualFunctionsEnabled || a.MaxVirtualFunctions == nil || *a.MaxVirtualFunctions != 64 ||
		b.MaxVirtualFunctions == nil || *b.MaxVirtualFunctions != 0 || a.Status.Health != "OK" {
		t.Fatalf("unexpected function capabilities, zero count or bool defaults: %+v %+v", a, b)
	}
	actual := slices.Clone(f.calls)
	expected := []string{adapter, functions, next, first, unavailable, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected port, PCIe function or metrics lookup: %v", f.calls)
	}
}

func TestNetworkAdapterMissingFunctions(t *testing.T) {
	const adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
	for _, body := range []string{
		`{"Ports":{"@odata.id":"/redfish/v1/Chassis/rack/NetworkAdapters/B/Ports"}}`,
		`{"NetworkDeviceFunctions":null}`,
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			adapter: driveVolumeReply(http.StatusOK, body),
		}}
		nic, err := schemas.GetNetworkAdapter(f, adapter)
		if err != nil {
			t.Fatal(err)
		}
		items, err := nic.NetworkDeviceFunctions()
		if err != nil || items != nil || !slices.Equal(f.calls, []string{adapter}) {
			t.Fatalf("unexpected fallback to undeclared function collection: %+v %v %v", items, err, f.calls)
		}
	}
}
