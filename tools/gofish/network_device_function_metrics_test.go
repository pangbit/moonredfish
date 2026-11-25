package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestNetworkFunctionDeclaredMetrics(t *testing.T) {
	const adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
	const function = adapter + "/Functions/0"
	const metric = function + "/Telemetry/live"
	rx, tx := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		rx, tx = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		function: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q},"Links":{
				"PhysicalNetworkPortAssignment":{"@odata.id":%q},"NetworkAdapter":{"@odata.id":%q}
			}
		}`, metric, adapter+"/Ports/0", adapter)),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"RXBytes":%d,"TXBytes":%d,"RXFrames":16,"TXFrames":12,
			"RXUnicastFrames":12,"TXUnicastFrames":8,"RXMulticastFrames":2,"TXMulticastFrames":1,
			"RXAvgQueueDepthPercent":13.25,"TXAvgQueueDepthPercent":0,
			"RXQueuesFull":0,"TXQueuesFull":null,"RXQueuesEmpty":false,
			"Ethernet":{"NumOffloadedIPv4Conns":8},
			"Actions":{"#NetworkDeviceFunctionMetrics.ResetMetrics":{"target":"/redfish/v1/ignored/reset"}}
		}`, metric, rx, tx)),
	}}
	owner, err := schemas.GetNetworkDeviceFunction(f, function)
	if err != nil || owner == nil || !slices.Equal(f.calls, []string{function}) {
		t.Fatalf("unexpected function read or implicit metrics request: %+v %v %v", owner, err, f.calls)
	}
	result, err := owner.Metrics()
	if err != nil || result == nil || result.ODataID != metric {
		t.Fatalf("unexpected reported function metrics: %+v %v", result, err)
	}
	for _, v := range []struct {
		actual *int
		want   int64
	}{
		{result.RXBytes, rx}, {result.TXBytes, tx}, {result.RXFrames, 16}, {result.TXFrames, 12},
		{result.RXUnicastFrames, 12}, {result.TXUnicastFrames, 8},
		{result.RXMulticastFrames, 2}, {result.TXMulticastFrames, 1}, {result.RXQueuesFull, 0},
	} {
		if v.actual == nil || int64(*v.actual) != v.want {
			t.Fatalf("unexpected function traffic totals or queue counts: %+v", result)
		}
	}
	if result.TXQueuesFull != nil || result.RXQueuesEmpty || result.TXQueuesEmpty ||
		result.RXAvgQueueDepthPercent == nil || *result.RXAvgQueueDepthPercent != 13.25 ||
		result.TXAvgQueueDepthPercent == nil || *result.TXAvgQueueDepthPercent != 0 ||
		!slices.Equal(f.calls, []string{function, metric}) {
		t.Fatalf("unexpected queue observation or additional read: %+v %v", result, f.calls)
	}
}

func TestNetworkFunctionInlineMetrics(t *testing.T) {
	const function = "/redfish/v1/Chassis/rack/NetworkAdapters/B/Functions/0"
	const metric = function + "/Telemetry/live"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		function: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q,"Id":"expanded","RXQueuesEmpty":true,"TXQueuesFull":0}
		}`, metric)),
		metric: driveVolumeReply(http.StatusOK, `{"RXQueuesEmpty":null,"TXQueuesFull":1}`),
	}}
	owner, err := schemas.GetNetworkDeviceFunction(f, function)
	if err != nil {
		t.Fatal(err)
	}
	first, err := owner.Metrics()
	if err != nil || first == nil || !first.RXQueuesEmpty || first.TXQueuesFull == nil ||
		*first.TXQueuesFull != 0 || !slices.Equal(f.calls, []string{function}) {
		t.Fatalf("unexpected expanded metrics: %+v %v %v", first, err, f.calls)
	}
	next, err := owner.Metrics()
	if err != nil || next == nil || next.RXQueuesEmpty || next.TXQueuesFull == nil ||
		*next.TXQueuesFull != 1 || !slices.Equal(f.calls, []string{function, metric}) {
		t.Fatalf("unexpected subsequent linked metric: %+v %v %v", next, err, f.calls)
	}
}
