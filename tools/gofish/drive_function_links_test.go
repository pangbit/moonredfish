package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveDeclaredPCIeAndNetworkFunctions(t *testing.T) {
	const disk = "/redfish/v1/Chassis/rack/Drives/0"
	const first = "/redfish/v1/Chassis/rack/PCIeDevices/card/Functions/0"
	const missing = "/redfish/v1/Chassis/rack/PCIeDevices/card/Functions/unavailable"
	const second = "/redfish/v1/Chassis/rack/PCIeDevices/card/Functions/1"
	const net = "/redfish/v1/Chassis/rack/NetworkAdapters/card/Functions/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		disk: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"PCIeFunctions":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"NetworkDeviceFunctions":[{"@odata.id":%q}],"Endpoints":[{"@odata.id":"/redfish/v1/Fabrics/unused/Endpoints/0"}]}
		}`, first, missing, second, net)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","ClassCode":"0x010802",
			"Links":{"NetworkDeviceFunctions":[{"@odata.id":"/redfish/v1/NetworkAdapters/unused/Functions/0"}]}}`, first)),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic PCIe function unavailable"}}`),
		second:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1","Status":{"Health":"Warning"}}`, second)),
		net: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","NetDevFuncType":"Ethernet","DeviceEnabled":false,
			"Metrics":{"@odata.id":%q}}`, net, net+"/Telemetry")),
	}}
	owner, err := schemas.GetDrive(f, disk)
	if err != nil || !slices.Equal(f.calls, []string{disk}) {
		t.Fatalf("unexpected drive or implicit function GET: %+v %v %v", owner, err, f.calls)
	}
	functions, err := owner.PCIeFunctions()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(functions) != 2 || functions[0].ODataID != first || functions[0].ClassCode != "0x010802" ||
		functions[1].ODataID != second || functions[1].Status.Health != "Warning" {
		t.Fatalf("unexpected PCIe function order, data or 404: %+v %v", functions, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected reverse or endpoint navigation: %v", f.calls)
	}
	nics, err := owner.NetworkDeviceFunctions()
	if err != nil || len(nics) != 1 || nics[0].ODataID != net || nics[0].ID != functions[0].ID ||
		nics[0].NetDevFuncType != "Ethernet" || nics[0].DeviceEnabled || !slices.Equal(f.calls[4:], []string{net}) {
		t.Fatalf("unexpected NIC function observation or nested request: %+v %v %v", nics, err, f.calls)
	}
}

func TestDriveFunctionLinksDoNotFallbackToEndpoints(t *testing.T) {
	const disk = "/redfish/v1/Chassis/rack/Drives/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		disk: driveVolumeReply(http.StatusOK, `{
			"PCIeFunctions":[{"@odata.id":"/redfish/v1/Chassis/rack/PCIeDevices/card/Functions/0"}],
			"Links":{"NetworkDeviceFunctions":null,"Endpoints":[{"@odata.id":"/redfish/v1/Fabrics/unused/Endpoints/0"}]}
		}`),
	}}
	owner, err := schemas.GetDrive(f, disk)
	if err != nil {
		t.Fatal(err)
	}
	a, aErr := owner.PCIeFunctions()
	b, bErr := owner.NetworkDeviceFunctions()
	if aErr != nil || len(a) != 0 || bErr != nil || len(b) != 0 || !slices.Equal(f.calls, []string{disk}) {
		t.Fatalf("unexpected inferred function or endpoint reads: %+v %v %+v %v %v", a, aErr, b, bErr, f.calls)
	}
}
