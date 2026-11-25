package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDeclaredPhysicalPortMetrics(t *testing.T) {
	const adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/0"
	const ports = adapter + "/Ports"
	const port = ports + "/0"
	const metric = port + "/Telemetry/wire"
	rx, tx := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		rx, tx = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		adapter: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Ports":{"@odata.id":%q},"Metrics":{"@odata.id":%q},"NetworkDeviceFunctions":{"@odata.id":%q}
		}`, ports, adapter+"/Telemetry/adapter", adapter+"/Functions")),
		ports: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, port)),
		port: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"LinkStatus":"LinkUp","Metrics":{"@odata.id":%q},"Links":{"EthernetInterfaces":[{"@odata.id":%q}]}
		}`, metric, port+"/Interfaces/0")),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"RXBytes":%d,"TXBytes":%d,"RXErrors":0,"TXErrors":null,"Networking":{"RXDiscards":12},
			"Actions":{"#PortMetrics.ResetMetrics":{"target":"/redfish/v1/ignored/reset"}}
		}`, metric, rx, tx)),
	}}
	owner, err := schemas.GetNetworkAdapter(f, adapter)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.Ports()
	if err != nil || len(items) != 1 || !slices.Equal(f.calls, []string{adapter, ports, port}) {
		t.Fatalf("unexpected physical port or implicit metrics read: %+v %v %v", items, err, f.calls)
	}
	result, err := items[0].Metrics()
	if err != nil || result == nil || result.ODataID != metric ||
		result.RXBytes == nil || int64(*result.RXBytes) != rx ||
		result.TXBytes == nil || int64(*result.TXBytes) != tx ||
		result.RXErrors == nil || *result.RXErrors != 0 || result.TXErrors != nil {
		t.Fatalf("unexpected port wire totals: %+v %v", result, err)
	}
	if !slices.Equal(f.calls, []string{adapter, ports, port, metric}) {
		t.Fatalf("unexpected adapter metrics, function, interface or reset request: %v", f.calls)
	}
}

func TestPhysicalPortInlineMetrics(t *testing.T) {
	const port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
	const metric = port + "/Telemetry/wire"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		port: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q,"Id":"saved","RXErrors":0}
		}`, metric)),
		metric: driveVolumeReply(http.StatusOK, `{"RXErrors":4}`),
	}}
	owner, err := schemas.GetPort(f, port)
	if err != nil {
		t.Fatal(err)
	}
	first, err := owner.Metrics()
	if err != nil || first == nil || first.RXErrors == nil || *first.RXErrors != 0 ||
		first.TXErrors != nil || !slices.Equal(f.calls, []string{port}) {
		t.Fatalf("unexpected inline port reading: %+v %v %v", first, err, f.calls)
	}
	next, err := owner.Metrics()
	if err != nil || next == nil || next.RXErrors == nil || *next.RXErrors != 4 ||
		!slices.Equal(f.calls, []string{port, metric}) {
		t.Fatalf("unexpected linked port reading: %+v %v %v", next, err, f.calls)
	}
}
