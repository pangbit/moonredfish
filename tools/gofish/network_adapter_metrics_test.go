package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisDeclaredNetworkAdapterMetrics(t *testing.T) {
	const enclosure = "/redfish/v1/Chassis/rack"
	const adapters = enclosure + "/NetworkAdapters"
	const adapter = adapters + "/B"
	const metric = adapter + "/Telemetry/counters"
	rx, tx := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		rx, tx = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		enclosure: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"NetworkAdapters":{"@odata.id":%q}}`, adapters)),
		adapters:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, adapter)),
		adapter: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q},"Ports":{"@odata.id":%q},"NetworkDeviceFunctions":{"@odata.id":%q}
		}`, metric, adapter+"/Ports", adapter+"/Functions")),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"CPUCorePercent":23.5,"HostBusRXPercent":0,"HostBusTXPercent":null,"RXBytes":%d,"TXBytes":%d,
			"RXUnicastFrames":16,"TXUnicastFrames":17,"RXMulticastFrames":3,"TXMulticastFrames":0,
			"NCSIRXBytes":256,"NCSITXBytes":null,"NCSIRXFrames":2,
			"Actions":{"#NetworkAdapterMetrics.ResetMetrics":{"target":"/redfish/v1/ignored/reset"}}
		}`, metric, rx, tx)),
	}}
	chassis, err := schemas.GetChassis(f, enclosure)
	if err != nil {
		t.Fatal(err)
	}
	nics, err := chassis.NetworkAdapters()
	if err != nil || len(nics) != 1 || !slices.Equal(f.calls, []string{enclosure, adapters, adapter}) {
		t.Fatalf("unexpected adapter collection or implicit metrics request: %+v %v %v", nics, err, f.calls)
	}
	result, err := nics[0].Metrics()
	if err != nil || result == nil || result.ODataID != metric {
		t.Fatalf("unexpected reported adapter metrics: %+v %v", result, err)
	}
	if result.CPUCorePercent == nil || *result.CPUCorePercent != 23.5 || result.HostBusRXPercent == nil ||
		*result.HostBusRXPercent != 0 || result.HostBusTXPercent != nil ||
		result.NCSITXBytes != nil || result.NCSITXFrames != nil {
		t.Fatalf("unexpected adapter and host-bus utilization: %+v", result)
	}
	for _, v := range []struct {
		actual *int
		want   int64
	}{
		{result.RXBytes, rx}, {result.TXBytes, tx},
		{result.RXUnicastFrames, 16}, {result.TXUnicastFrames, 17},
		{result.RXMulticastFrames, 3}, {result.TXMulticastFrames, 0},
		{result.NCSIRXBytes, 256}, {result.NCSIRXFrames, 2},
	} {
		if v.actual == nil || int64(*v.actual) != v.want {
			t.Fatalf("unexpected independent adapter count: %+v", result)
		}
	}
	if !slices.Equal(f.calls, []string{enclosure, adapters, adapter, metric}) {
		t.Fatalf("unexpected port, function, or action request: %v", f.calls)
	}
}

func TestNetworkAdapterInlineMetrics(t *testing.T) {
	const adapter = "/redfish/v1/Chassis/rack/NetworkAdapters/B"
	const metric = adapter + "/Telemetry/counters"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		adapter: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Metrics":{"@odata.id":%q,"Id":"snapshot","RXBytes":0}}`, metric)),
		metric:  driveVolumeReply(http.StatusOK, `{"RXBytes":64}`),
	}}
	nic, err := schemas.GetNetworkAdapter(f, adapter)
	if err != nil {
		t.Fatal(err)
	}
	first, err := nic.Metrics()
	if err != nil || first == nil || first.RXBytes == nil ||
		*first.RXBytes != 0 || !slices.Equal(f.calls, []string{adapter}) {
		t.Fatalf("unexpected inline result: %+v %v %v", first, err, f.calls)
	}
	next, err := nic.Metrics()
	if err != nil || next == nil || next.RXBytes == nil ||
		*next.RXBytes != 64 || !slices.Equal(f.calls, []string{adapter, metric}) {
		t.Fatalf("unexpected linked result: %+v %v %v", next, err, f.calls)
	}
}
