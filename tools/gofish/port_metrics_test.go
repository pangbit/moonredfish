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

func TestReportedPortNetworkingCounters(t *testing.T) {
	const port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
	const metric = port + "/Telemetry/wire"
	rx, tx := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		rx, tx = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		port: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Metrics":{"@odata.id":%q},"Links":{"EthernetInterfaces":[{"@odata.id":"/redfish/v1/Chassis/rack/EthernetInterfaces/0"}]}
		}`, metric)),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"RXErrors":13,"TXErrors":4,"Networking":{
				"RXFrames":%d,"TXFrames":%d,"RXBroadcastFrames":3,"TXBroadcastFrames":4,
				"RXUnicastFrames":14,"TXUnicastFrames":17,"RXMulticastFrames":2,"TXMulticastFrames":5,
				"RXDiscards":0,"TXDiscards":null,"RXFCSErrors":1,"RDMARXBytes":32768
			}
		}`, rx, tx)),
	}}
	owner, err := schemas.GetPort(f, port)
	if err != nil {
		t.Fatal(err)
	}
	result, err := owner.Metrics()
	if err != nil || result == nil {
		t.Fatalf("unexpected declared port metrics: %+v %v", result, err)
	}
	net := result.Networking
	for _, v := range []struct {
		actual *int
		want   int64
	}{
		{net.RXFrames, rx}, {net.TXFrames, tx}, {net.RXBroadcastFrames, 3}, {net.TXBroadcastFrames, 4},
		{net.RXUnicastFrames, 14}, {net.TXUnicastFrames, 17}, {net.RXMulticastFrames, 2}, {net.TXMulticastFrames, 5},
		{net.RXDiscards, 0}, {net.RXFCSErrors, 1}, {result.RXErrors, 13}, {result.TXErrors, 4},
	} {
		if v.actual == nil || int64(*v.actual) != v.want {
			t.Fatalf("unexpected reported networking and base error totals: %+v", result)
		}
	}
	if net.TXDiscards != nil || !slices.Equal(f.calls, []string{port, metric}) {
		t.Fatalf("unexpected discard presence or extra lookup: %+v %v", net, f.calls)
	}
}

func TestReportedPortTransceiverTotals(t *testing.T) {
	const port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
	const metric = port + "/Telemetry/wire"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		port: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Metrics":{"@odata.id":%q}}`, metric)),
		metric: driveVolumeReply(http.StatusOK, `{
			"RXBytes":1048576,"Transceivers":[
				{"RXInputPowerMilliWatts":0.375,"TXOutputPowerMilliWatts":0.65,"TXBiasCurrentMilliAmps":7.25,
				"SupplyVoltage":3.31,"WavelengthNanometers":"01310.0","ByLane":[{"LaneId":0,"RXInputPowerMilliWatts":0.125}]},
				{"RXInputPowerMilliWatts":null,"TXOutputPowerMilliWatts":0.0,"SupplyVoltage":3.28}
			]
		}`),
	}}
	owner, err := schemas.GetPort(f, port)
	if err != nil {
		t.Fatal(err)
	}
	value, err := owner.Metrics()
	if err != nil || value == nil || len(value.Transceivers) != 2 || value.RXBytes == nil || *value.RXBytes != 1048576 {
		t.Fatalf("unexpected transceiver list or base counter: %+v %v", value, err)
	}
	first, second := value.Transceivers[0], value.Transceivers[1]
	for _, v := range []struct {
		actual *float64
		want   float64
	}{
		{first.RXInputPowerMilliWatts, 0.375}, {first.TXOutputPowerMilliWatts, 0.65},
		{first.TXBiasCurrentMilliAmps, 7.25}, {first.SupplyVoltage, 3.31},
		{second.TXOutputPowerMilliWatts, 0.0}, {second.SupplyVoltage, 3.28},
	} {
		if v.actual == nil || *v.actual != v.want {
			t.Fatalf("unexpected reported measurements: %+v", value.Transceivers)
		}
	}
	if first.WavelengthNanometers != "01310.0" || second.WavelengthNanometers != "" ||
		second.RXInputPowerMilliWatts != nil || second.TXBiasCurrentMilliAmps != nil ||
		!slices.Equal(f.calls, []string{port, metric}) {
		t.Fatalf("unexpected transceiver spelling, presence or extra lookup: %+v %v", value, f.calls)
	}
}

func TestReportedPortTransceiverLanes(t *testing.T) {
	const port = "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0"
	const metric = port + "/Telemetry/wire"
	largest := ^uint(0)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		port: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Metrics":{"@odata.id":%q}}`, metric)),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Transceivers":[
			{"RXInputPowerMilliWatts":0.9,"ByLane":[
				{"LaneId":2,"RXInputPowerMilliWatts":0.125,"TXOutputPowerMilliWatts":0.25,"TXBiasCurrentMilliAmps":3.125},
				{"LaneId":0,"RXInputPowerMilliWatts":0.0,"TXOutputPowerMilliWatts":null},
				{"LaneId":%d,"RXInputPowerMilliWatts":0.25}]},
			{"RXInputPowerMilliWatts":0.7,"ByLane":[{"LaneId":0,"RXInputPowerMilliWatts":0.375},
				{"LaneId":null,"TXBiasCurrentMilliAmps":0}]},
			{"ByLane":[]}
		]}`, largest)),
	}}
	owner, err := schemas.GetPort(f, port)
	if err != nil {
		t.Fatal(err)
	}
	value, err := owner.Metrics()
	if err != nil || value == nil || len(value.Transceivers) != 3 {
		t.Fatalf("unexpected reported transceivers: %+v %v", value, err)
	}
	first, second, empty := value.Transceivers[0], value.Transceivers[1], value.Transceivers[2]
	if len(first.ByLane) != 3 || len(second.ByLane) != 2 || len(empty.ByLane) != 0 ||
		first.RXInputPowerMilliWatts == nil || *first.RXInputPowerMilliWatts != 0.9 ||
		second.RXInputPowerMilliWatts == nil || *second.RXInputPowerMilliWatts != 0.7 {
		t.Fatalf("unexpected lane groups or independent transceiver totals: %+v", value)
	}
	for i, want := range []uint{2, 0, largest} {
		if got := first.ByLane[i].LaneID; got == nil || *got != want {
			t.Fatalf("unexpected first transceiver lane order or id: %+v", first.ByLane)
		}
	}
	a, b, d, e := first.ByLane[0], first.ByLane[1], second.ByLane[0], second.ByLane[1]
	if d.LaneID == nil || *d.LaneID != 0 || e.LaneID != nil ||
		a.RXInputPowerMilliWatts == nil || *a.RXInputPowerMilliWatts != 0.125 ||
		a.TXOutputPowerMilliWatts == nil || *a.TXOutputPowerMilliWatts != 0.25 ||
		a.TXBiasCurrentMilliAmps == nil || *a.TXBiasCurrentMilliAmps != 3.125 ||
		b.RXInputPowerMilliWatts == nil || *b.RXInputPowerMilliWatts != 0 ||
		b.TXOutputPowerMilliWatts != nil || b.TXBiasCurrentMilliAmps != nil ||
		d.RXInputPowerMilliWatts == nil || *d.RXInputPowerMilliWatts != 0.375 ||
		e.TXBiasCurrentMilliAmps == nil || *e.TXBiasCurrentMilliAmps != 0 ||
		!slices.Equal(f.calls, []string{port, metric}) {
		t.Fatalf("unexpected lane metrics, presence or extra read: %+v %v", value, f.calls)
	}
}

func TestReportedPortPCIeCounters(t *testing.T) {
	const port = "/redfish/v1/Fabrics/pcie/Switches/root/Ports/0"
	const metric = port + "/Telemetry/wire"
	bytes, count := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		bytes, count = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		port: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Metrics":{"@odata.id":%q}}`, metric)),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"RXBytes":256,"TXBytes":128,
			"PCIeMetrics":{"OutboundReadTLPBytes":%d,"OutboundReadTLPCount":%d,
				"OutboundWriteTLPBytes":1024,"OutboundWriteTLPCount":12,
				"OutboundCompletionTLPBytes":256,"OutboundCompletionTLPCount":7,
				"CompletionCreditExhaustionDrops":0,"NPCreditExhaustionDrops":null,"TagUnavailabilityDrops":1},
			"PCIeErrors":{"CorrectableErrorCount":99}
		}`, bytes, count)),
	}}
	owner, err := schemas.GetPort(f, port)
	if err != nil {
		t.Fatal(err)
	}
	result, err := owner.Metrics()
	if err != nil || result == nil {
		t.Fatalf("unexpected linked PCIe port observation: %+v %v", result, err)
	}
	pcie := result.PCIeMetrics
	for _, v := range []struct {
		actual *int
		want   int64
	}{
		{pcie.OutboundReadTLPBytes, bytes}, {pcie.OutboundReadTLPCount, count},
		{pcie.OutboundWriteTLPBytes, 1024}, {pcie.OutboundWriteTLPCount, 12},
		{pcie.OutboundCompletionTLPBytes, 256}, {pcie.OutboundCompletionTLPCount, 7},
		{pcie.CompletionCreditExhaustionDrops, 0}, {pcie.TagUnavailabilityDrops, 1},
		{result.RXBytes, 256}, {result.TXBytes, 128},
	} {
		if v.actual == nil || int64(*v.actual) != v.want {
			t.Fatalf("unexpected independent base and PCIe totals: %+v", result)
		}
	}
	if pcie.NPCreditExhaustionDrops != nil || !slices.Equal(f.calls, []string{port, metric}) {
		t.Fatalf("unexpected count presence or extra request: %+v %v", result, f.calls)
	}
}

func TestReportedPortPCIeReliabilityCounters(t *testing.T) {
	const port = "/redfish/v1/Fabrics/pcie/Switches/root/Ports/0"
	const metric = port + "/Telemetry/wire"
	correctable, replay := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		correctable, replay = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		port: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Metrics":{"@odata.id":%q}}`, metric)),
		metric: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"RXErrors":4,"PCIeMetrics":{"CompletionCreditExhaustionDrops":9},
			"PCIeErrors":{"CorrectableErrorCount":%d,"NonFatalErrorCount":0,"FatalErrorCount":null,
				"BadDLLPCount":7,"BadTLPCount":8,"FlowControlTimeoutErrors":2,
				"L0ToRecoveryCount":1,"NAKReceivedCount":3,"NAKSentCount":5,
				"ReplayCount":%d,"ReplayRolloverCount":0}
		}`, correctable, replay)),
	}}
	owner, err := schemas.GetPort(f, port)
	if err != nil {
		t.Fatal(err)
	}
	result, err := owner.Metrics()
	if err != nil || result == nil {
		t.Fatalf("unexpected reported PCIe port measures: %+v %v", result, err)
	}
	pcie := result.PCIeErrors
	for _, v := range []struct {
		actual *int
		want   int64
	}{
		{pcie.CorrectableErrorCount, correctable}, {pcie.NonFatalErrorCount, 0},
		{pcie.BadDLLPCount, 7}, {pcie.BadTLPCount, 8}, {pcie.FlowControlTimeoutErrors, 2},
		{pcie.L0ToRecoveryCount, 1}, {pcie.NAKReceivedCount, 3}, {pcie.NAKSentCount, 5},
		{pcie.ReplayCount, replay}, {pcie.ReplayRolloverCount, 0},
		{result.RXErrors, 4}, {result.PCIeMetrics.CompletionCreditExhaustionDrops, 9},
	} {
		if v.actual == nil || int64(*v.actual) != v.want {
			t.Fatalf("unexpected independent error, replay or drop count: %+v", result)
		}
	}
	if pcie.FatalErrorCount != nil || pcie.UnsupportedRequestCount != nil ||
		!slices.Equal(f.calls, []string{port, metric}) {
		t.Fatalf("unexpected count presence or extra read: %+v %v", result, f.calls)
	}
}
