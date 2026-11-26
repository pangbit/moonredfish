package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"os"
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

func TestNetworkFunctionDeclaredAssignedPort(t *testing.T) {
	const adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/0"
	const function = adapter + "/Functions/0"
	const assigned = adapter + "/Ports/0"
	const other = "/redfish/v1/Chassis/other/NetworkAdapters/0/Ports/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		function: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"AssignablePhysicalNetworkPorts":[{"@odata.id":%q},{"@odata.id":%q}],
			"PhysicalNetworkPortAssignment":{"@odata.id":%q},
			"Links":{
				"PhysicalNetworkPortAssignment":{"@odata.id":%q,"Id":"0","LinkStatus":"LinkDown"},
				"PhysicalPortAssignment":{"@odata.id":%q},"PCIeFunction":{"@odata.id":%q}
			}
		}`, other, assigned, other, assigned, adapter+"/LegacyPorts/0", adapter+"/PCIeFunctions/0")),
		assigned: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"0","LinkStatus":"LinkUp","CurrentSpeedGbps":25,"Metrics":{"@odata.id":%q}
		}`, assigned, assigned+"/Telemetry/wire")),
		other: driveVolumeReply(http.StatusOK, `{"Id":"0","LinkStatus":"NoLink"}`),
	}}
	owner, err := schemas.GetNetworkDeviceFunction(f, function)
	if err != nil {
		t.Fatal(err)
	}
	port, err := owner.PhysicalNetworkPortAssignment()
	if err != nil || port == nil || port.ODataID != assigned || port.LinkStatus != "LinkUp" ||
		port.CurrentSpeedGbps == nil || *port.CurrentSpeedGbps != 25 || !slices.Equal(f.calls, []string{function, assigned}) {
		t.Fatalf("unexpected assignment or extra resource read: %+v %v %v", port, err, f.calls)
	}
}

func TestNetworkFunctionNoAssignedPortFallback(t *testing.T) {
	const function = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0"
	const port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
	for _, body := range []string{
		fmt.Sprintf(`{"PhysicalNetworkPortAssignment":{"@odata.id":%q},"Links":{"PhysicalPortAssignment":{"@odata.id":%q}},"AssignablePhysicalNetworkPorts":[{"@odata.id":%q}]}`, port, port, port),
		fmt.Sprintf(`{"PhysicalNetworkPortAssignment":{"@odata.id":%q},"Links":{"PhysicalNetworkPortAssignment":null}}`, port),
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			function: driveVolumeReply(http.StatusOK, body),
		}}
		owner, err := schemas.GetNetworkDeviceFunction(f, function)
		if err != nil {
			t.Fatal(err)
		}
		value, err := owner.PhysicalNetworkPortAssignment()
		if err != nil || value != nil || !slices.Equal(f.calls, []string{function}) {
			t.Fatalf("unexpected result for an undeclared modern assignment: %+v %v %v", value, err, f.calls)
		}
	}
}

func TestNetworkFunctionDeclaredPCIeAssociation(t *testing.T) {
	const function = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0"
	const linked = "/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"
	const other = "/redfish/v1/Chassis/bay/PCIeDevices/card/PCIeFunctions/0"
	const port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		function: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"0","PCIeFunction":{"@odata.id":%q},
			"Links":{"PCIeFunction":{"@odata.id":%q},"PhysicalNetworkPortAssignment":{"@odata.id":%q}}
		}`, other, linked, port)),
		linked: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"0","DeviceClass":"NetworkController","FunctionId":0,
			"Links":{"NetworkDeviceFunctions":[{"@odata.id":%q}],"Drives":[{"@odata.id":"/redfish/v1/Drives/unrequested"}]}
		}`, linked, function)),
		other: driveVolumeReply(http.StatusOK, `{"Id":"0","DeviceClass":"MassStorageController"}`),
	}}
	owner, err := schemas.GetNetworkDeviceFunction(f, function)
	if err != nil {
		t.Fatal(err)
	}
	value, err := owner.PCIeFunction()
	if err != nil || value == nil || value.ODataID != linked || value.ID != owner.ID ||
		value.DeviceClass != "NetworkController" || value.FunctionID == nil || *value.FunctionID != 0 ||
		!slices.Equal(f.calls, []string{function, linked}) {
		t.Fatalf("unexpected exact PCIe association, loop or extra link: %+v %v %v", value, err, f.calls)
	}
}

func TestNetworkFunctionNoPCIeAssociationFallback(t *testing.T) {
	const function = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0"
	for _, body := range []string{
		`{"PCIeFunction":{"@odata.id":"/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"}}`,
		`{"Links":{"PCIeFunction":null}}`,
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			function: driveVolumeReply(http.StatusOK, body),
		}}
		owner, err := schemas.GetNetworkDeviceFunction(f, function)
		if err != nil {
			t.Fatal(err)
		}
		value, err := owner.PCIeFunction()
		if err != nil || value != nil || !slices.Equal(f.calls, []string{function}) {
			t.Fatalf("PCIe function fallback was unexpectedly inferred: %+v %v %v", value, err, f.calls)
		}
	}
}

func TestPCIeFunctionDeclaredNetworkDevices(t *testing.T) {
	const owner = "/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"
	const first = "/redfish/v1/Chassis/rack/NetworkAdapters/A/Functions/0"
	const unavailable = "/redfish/v1/Chassis/rack/NetworkAdapters/A/Functions/unavailable"
	const last = "/redfish/v1/Chassis/rack/NetworkAdapters/B/Functions/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"NetworkDeviceFunctions":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"Drives":[{"@odata.id":"/redfish/v1/Drives/unrequested"}],
			"EthernetInterfaces":[{"@odata.id":"/redfish/v1/Chassis/rack/EthernetInterfaces/0"}]
		}}`, first, unavailable, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"0","NetDevFuncType":"Ethernet",
			"Links":{"PCIeFunction":{"@odata.id":%q}},"Metrics":{"@odata.id":%q}
		}`, first, owner, first+"/Telemetry/live")),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		last: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"0","NetDevFuncType":"InfiniBand"
		}`, last)),
	}}
	pcie, err := schemas.GetPCIeFunction(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := pcie.NetworkDeviceFunctions()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[1].ODataID != last || items[0].ID != items[1].ID ||
		items[0].NetDevFuncType != "Ethernet" || items[1].NetDevFuncType != "InfiniBand" {
		t.Fatalf("unexpected direct link order, identity or failure: %+v %v", items, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, first, unavailable, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected collection, reverse, drive, interface or metrics lookup: %v", f.calls)
	}
}

func TestPCIeFunctionMissingNetworkDevices(t *testing.T) {
	const owner = "/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0"
	for _, body := range []string{
		`{"NetworkDeviceFunctions":{"@odata.id":"/redfish/v1/Chassis/rack/NetworkAdapters/A/Functions"}}`,
		`{"Links":{"NetworkDeviceFunctions":null}}`,
		`{"Links":{"NetworkDeviceFunctions":[]}}`,
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			owner: driveVolumeReply(http.StatusOK, body),
		}}
		pcie, err := schemas.GetPCIeFunction(f, owner)
		if err != nil {
			t.Fatal(err)
		}
		items, err := pcie.NetworkDeviceFunctions()
		if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{owner}) {
			t.Fatalf("unexpected probe for unreported or empty associations: %+v %v %v", items, err, f.calls)
		}
	}
}

func savedFunctionReports(t *testing.T) map[string]schemas.NetworkDeviceFunction {
	t.Helper()
	data, err := os.ReadFile("../fixtures/function-assignable-port-counts.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct {
		Resources map[string]schemas.NetworkDeviceFunction `json:"resources"`
	}
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	return archive.Resources
}

const savedFunctionBase = "/redfish/v1/Chassis/demo/NetworkAdapters/A/NetworkDeviceFunctions/"

func TestSavedAssignablePortCounts(t *testing.T) {
	functions := savedFunctionReports(t)
	for _, tc := range []struct {
		id     string
		modern int
		legacy int
	}{{"1", 7, 0}, {"2", 0, 0}, {"3", 0, 3}} {
		device, ok := functions[savedFunctionBase+tc.id]
		if !ok || device.AssignablePhysicalNetworkPortsCount != tc.modern || device.AssignablePhysicalPortsCount != tc.legacy {
			t.Errorf("function %s: got modern %d, legacy %d, want %d and %d", tc.id,
				device.AssignablePhysicalNetworkPortsCount, device.AssignablePhysicalPortsCount, tc.modern, tc.legacy)
		}
	}
}

func TestSavedNetworkFunctionLimits(t *testing.T) {
	functions := savedFunctionReports(t)
	rows := functions[savedFunctionBase+"1"].Limits
	want := []string{
		`["Egress",1200,36,800,24]`,
		`["",null,null,null,null]`,
		`["Ingress",0,null,null,null]`,
	}
	if len(rows) != len(want) {
		t.Fatalf("got %d limit rows, want %d", len(rows), len(want))
	}
	for i, row := range rows {
		got, err := json.Marshal([]any{row.Direction, row.BurstBytesPerSecond, row.BurstPacketsPerSecond,
			row.SustainedBytesPerSecond, row.SustainedPacketsPerSecond})
		if err != nil || string(got) != want[i] {
			t.Errorf("row %d: got %s (%v), want %s", i, got, err, want[i])
		}
	}
	empty, omitted := functions[savedFunctionBase+"2"].Limits, functions[savedFunctionBase+"3"].Limits
	if empty == nil || len(empty) != 0 || omitted != nil {
		t.Fatal("expected an empty limit list on function 2 and no list on function 3")
	}
}

func TestSavedVirtualFunctionAllocation(t *testing.T) {
	functions := savedFunctionReports(t)
	for _, tc := range []struct {
		id                 string
		allocated, maximum int
		enabled            bool
	}{{"1", 6, 32, true}, {"2", 0, 8, false}, {"3", 0, 64, true}} {
		device := functions[savedFunctionBase+tc.id]
		if device.VirtualFunctionAllocation != tc.allocated || device.MaxVirtualFunctions == nil ||
			*device.MaxVirtualFunctions != tc.maximum || device.VirtualFunctionsEnabled != tc.enabled {
			t.Errorf("saved function %s: unexpected allocation, maximum or enable flag", tc.id)
		}
	}
	// A fresh GoFish value decodes null to the same int zero as an omitted field.
	var device schemas.NetworkDeviceFunction
	if err := json.Unmarshal([]byte(`{"VirtualFunctionAllocation":null}`), &device); err != nil || device.VirtualFunctionAllocation != 0 {
		t.Fatalf("null allocation decoded as %d (%v)", device.VirtualFunctionAllocation, err)
	}
}

func TestSavedInfiniBandMTU(t *testing.T) {
	functions := savedFunctionReports(t)
	for _, tc := range []struct{ id, want string }{
		{"1", `[2048,[4096,null,1024,4096]]`},
		{"2", `[null,[]]`},
		{"3", `[null,null]`},
	} {
		device, ok := functions[savedFunctionBase+tc.id]
		ib := device.InfiniBand
		got, err := json.Marshal([]any{ib.MTUSize, ib.SupportedMTUSizes})
		if !ok || err != nil || string(got) != tc.want {
			t.Errorf("saved function %s: got %s (%v), want %s", tc.id, got, err, tc.want)
		}
	}
	// Explicit null and omitted properties both decode to nil on a fresh GoFish value.
	for _, body := range []string{`{"InfiniBand":{}}`, `{"InfiniBand":{"MTUSize":null,"SupportedMTUSizes":null}}`} {
		var device schemas.NetworkDeviceFunction
		if err := json.Unmarshal([]byte(body), &device); err != nil {
			t.Fatal(err)
		}
		if device.InfiniBand.MTUSize != nil || device.InfiniBand.SupportedMTUSizes != nil {
			t.Fatal("expected nil MTU size and supported list")
		}
	}
}

func TestSavedEthernetFunctionMTU(t *testing.T) {
	functions := savedFunctionReports(t)
	for _, tc := range []struct{ id, want string }{
		{"1", `[1500,9000]`},
		{"2", `[0,null]`},
		{"3", `[null,null]`},
	} {
		device, ok := functions[savedFunctionBase+tc.id]
		ethernet := device.Ethernet
		got, err := json.Marshal([]any{ethernet.MTUSize, ethernet.MTUSizeMaximum})
		if !ok || err != nil || string(got) != tc.want {
			t.Errorf("function %s: got %s (%v), want %s", tc.id, got, err, tc.want)
		}
	}
}

func TestSavedEthernetAdditionalProtocols(t *testing.T) {
	functions := savedFunctionReports(t)
	for _, tc := range []struct{ id, want string }{
		{"1", `["RoCE","iSCSI","RoCE","FutureProtocol"]`},
		{"2", `[]`},
		{"3", `null`},
	} {
		device, ok := functions[savedFunctionBase+tc.id]
		got, err := json.Marshal(device.Ethernet.AdditionalProtocols)
		if !ok || err != nil || string(got) != tc.want {
			t.Errorf("function %s: got %s (%v), want %s", tc.id, got, err, tc.want)
		}
	}
	// GoFish uses a slice of string-backed Protocol values.
	for _, tc := range []struct{ ethernet, want string }{
		{`{}`, `null`},
		{`{"AdditionalProtocols":null}`, `null`},
		{`{"AdditionalProtocols":[null,"","FutureProtocol"]}`, `["","","FutureProtocol"]`},
	} {
		var ethernet schemas.Ethernet
		if err := json.Unmarshal([]byte(tc.ethernet), &ethernet); err != nil {
			t.Fatal(err)
		}
		got, err := json.Marshal(ethernet.AdditionalProtocols)
		if err != nil || string(got) != tc.want {
			t.Errorf("archived %s: got %s (%v), want %s", tc.ethernet, got, err, tc.want)
		}
	}
}
