package main

import (
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"strconv"
	"strings"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func decodePortFixture(suffix string) (*schemas.Port, error) {
	const prefix = `{"Id":"port-1"`
	port := new(schemas.Port)
	err := json.Unmarshal([]byte(prefix+suffix+"}"), port)
	return port, err
}

func TestPortLinkStatus(t *testing.T) {
	cases := []struct {
		name   string
		suffix string
		want   string
	}{
		{"link_up", `,"LinkStatus":"LinkUp"`, "LinkUp"},
		{"link_down", `,"LinkStatus":"LinkDown"`, "LinkDown"},
		{"no_link", `,"LinkStatus":"NoLink"`, "NoLink"},
		{"missing", ``, ""},
		{"null", `,"LinkStatus":null`, ""},
		{"empty_string", `,"LinkStatus":""`, ""},
		{"unknown", `,"LinkStatus":"FutureLinkState"`, "FutureLinkState"},
		{"zero", `,"LinkStatus":0`, "invalid"},
	}
	for _, probe := range cases {
		t.Run(probe.name, func(t *testing.T) {
			got := "invalid"
			if port, err := decodePortFixture(probe.suffix); err == nil {
				if port.ID != "port-1" {
					t.Fatal("unexpected synthetic port")
				}
				got = string(port.LinkStatus)
			}
			if got != probe.want {
				t.Fatalf("got %q, want %q", got, probe.want)
			}
		})
	}
}

func TestPortCurrentSpeed(t *testing.T) {
	cases := []struct {
		name   string
		suffix string
		want   string
		link   string
	}{
		{"fractional", `,"LinkStatus":"FutureLinkState","CurrentSpeedGbps":2.5`, "2.5", "FutureLinkState"},
		{"whole", `,"CurrentSpeedGbps":25`, "25", ""},
		{"missing", ``, "null", ""},
		{"null", `,"CurrentSpeedGbps":null`, "null", ""},
		{"zero", `,"LinkStatus":"LinkDown","CurrentSpeedGbps":0`, "0", "LinkDown"},
		{"string", `,"CurrentSpeedGbps":"2.5"`, "invalid", ""},
	}
	for _, probe := range cases {
		t.Run(probe.name, func(t *testing.T) {
			got := "invalid"
			if port, err := decodePortFixture(probe.suffix); err == nil {
				if string(port.LinkStatus) != probe.link {
					t.Fatal("unexpected synthetic port link status")
				}
				got = "null"
				if speed := port.CurrentSpeedGbps; speed != nil {
					got = strconv.FormatFloat(*speed, 'g', -1, 64)
				}
			}
			if got != probe.want {
				t.Fatalf("got %q, want %q", got, probe.want)
			}
		})
	}
}

type portInterfaceFixtureClient struct {
	schemas.TestClient
	bodies   map[string]string
	failures map[string]error
}

func (c *portInterfaceFixtureClient) Get(uri string) (*http.Response, error) {
	if failure := c.failures[uri]; failure != nil {
		return nil, failure
	}
	body, ok := c.bodies[uri]
	if !ok {
		return nil, fmt.Errorf("unregistered synthetic interface URI %q", uri)
	}
	return &http.Response{StatusCode: http.StatusOK, Body: io.NopCloser(strings.NewReader(body))}, nil
}

func TestPortEthernetInterfaceLinks(t *testing.T) {
	const base = "/redfish/v1/Systems/Synthetic/EthernetInterfaces/"
	const first = base + "1"
	const second = base + "2"
	client := &portInterfaceFixtureClient{
		bodies: map[string]string{
			first:      "{\"@odata.id\":\"" + first + "\",\"Id\":\"eth-a\",\"SpeedMbps\":1000,\"MTUSize\":1500}",
			second:     "{\"@odata.id\":\"" + second + "\",\"Id\":\"eth-b\",\"SpeedMbps\":10000,\"MTUSize\":9000}",
			base + "3": "{\"Id\":\"eth-unlinked\",\"SpeedMbps\":2500,\"MTUSize\":1500}",
		},
	}
	port, err := decodePortFixture(
		",\"CurrentSpeedGbps\":2.5,\"Links\":{\"EthernetInterfaces\":[{\"@odata.id\":\"" +
			second + "\"},{\"@odata.id\":\"" + first + "\"}]}",
	)
	if err != nil {
		t.Fatal(err)
	}
	port.SetClient(client)
	interfaces, err := port.EthernetInterfaces()
	if err != nil {
		t.Fatal(err)
	}
	want := []struct {
		uri, id        string
		speedMbps, mtu int
	}{
		{second, "eth-b", 10000, 9000},
		{first, "eth-a", 1000, 1500},
	}
	if len(interfaces) != len(want) {
		t.Fatalf("got %d interfaces, want %d", len(interfaces), len(want))
	}
	for i, expected := range want {
		got := interfaces[i]
		if got.ODataID != expected.uri || got.ID != expected.id ||
			got.SpeedMbps == nil || *got.SpeedMbps != expected.speedMbps ||
			got.MTUSize == nil || *got.MTUSize != expected.mtu {
			t.Fatalf("unexpected interface at index %d", i)
		}
	}
	if port.CurrentSpeedGbps == nil || *port.CurrentSpeedGbps != 2.5 {
		t.Fatal("unexpected port speed")
	}
}

func TestPortEthernetLinksPartialResult(t *testing.T) {
	const port = "/redfish/v1/Chassis/Synthetic/NetworkAdapters/1/Ports/partial"
	const prefix = "/redfish/v1/Systems/Synthetic/EthernetInterfaces/"
	const first = prefix + "1"
	const second = prefix + "2"
	const missing = prefix + "unavailable"
	client := &portInterfaceFixtureClient{
		bodies: map[string]string{
			port: fmt.Sprintf(
				`{"Links":{"EthernetInterfaces":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}}`,
				second, missing, first,
			),
			first:  fmt.Sprintf(`{"@odata.id":%q,"Id":"eth-a","SpeedMbps":2500,"MTUSize":1500}`, first),
			second: fmt.Sprintf(`{"@odata.id":%q,"Id":"eth-b","SpeedMbps":10000,"MTUSize":9000}`, second),
		},
		failures: map[string]error{missing: &schemas.Error{HTTPReturnedStatusCode: http.StatusNotFound}},
	}
	output, err := json.Marshal(portEthernetLinksJSON(client, port))
	if err != nil {
		t.Fatal(err)
	}
	want := fmt.Sprintf(
		`{"failures":{%q:404},"items":[`+
			`{"id":"eth-b","mtu_bytes":9000,"speed_mbps":10000,"uri":%q},`+
			`{"id":"eth-a","mtu_bytes":1500,"speed_mbps":2500,"uri":%q}]}`,
		missing, second, first,
	)
	if string(output) != want {
		t.Fatal("the in-memory comparison must retain both ordered interfaces and the per-URI 404")
	}
}

func savedPortCapabilityResources(t *testing.T) map[string]json.RawMessage {
	t.Helper()
	data, err := os.ReadFile("../fixtures/adapter-port-capabilities.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct {
		Resources map[string]json.RawMessage `json:"resources"`
	}
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	return archive.Resources
}

func TestSavedModernPortFlowControl(t *testing.T) {
	resources := savedPortCapabilityResources(t)
	const base = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/"
	for _, tc := range []struct{ id, local, negotiated, topLocal, topStatus string }{
		{"1", "TX_RX", "RX", "None", "TX"},
		{"2", "", "", "", "RX"},
	} {
		body := resources[base+tc.id]
		var modern schemas.Port
		var legacy schemas.NetworkPort
		if err := json.Unmarshal(body, &modern); err != nil {
			t.Fatal(err)
		}
		if err := json.Unmarshal(body, &legacy); err != nil {
			t.Fatal(err)
		}
		if string(modern.Ethernet.FlowControlConfiguration) != tc.local || string(modern.Ethernet.FlowControlStatus) != tc.negotiated {
			t.Errorf("port %s: Ethernet flow control = %q, %q", tc.id, modern.Ethernet.FlowControlConfiguration, modern.Ethernet.FlowControlStatus)
		}
		if string(legacy.FlowControlConfiguration) != tc.topLocal || string(legacy.FlowControlStatus) != tc.topStatus {
			t.Errorf("port %s: top-level flow control = %q, %q", tc.id, legacy.FlowControlConfiguration, legacy.FlowControlStatus)
		}
	}
}

func TestSavedPortEthernetSettings(t *testing.T) {
	resources := savedPortCapabilityResources(t)
	const owner = "/redfish/v1/Chassis/demo/NetworkAdapters/A"
	var adapter schemas.NetworkAdapter
	if err := json.Unmarshal(resources[owner], &adapter); err != nil {
		t.Fatal(err)
	}
	if adapter.LLDPEnabled {
		t.Fatal("expected the saved adapter to report LLDP disabled")
	}
	for _, tc := range []struct {
		id        string
		eee, lldp bool
	}{{"1", false, true}, {"2", false, false}} {
		var port schemas.Port
		if err := json.Unmarshal(resources[owner+"/Ports/"+tc.id], &port); err != nil {
			t.Fatal(err)
		}
		if port.Ethernet.EEEEnabled != tc.eee || port.Ethernet.LLDPEnabled != tc.lldp {
			t.Errorf("port %s: EEE %t, LLDP %t", tc.id, port.Ethernet.EEEEnabled, port.Ethernet.LLDPEnabled)
		}
	}
}

func TestSavedPortAutoSpeedNegotiation(t *testing.T) {
	resources := savedPortCapabilityResources(t)
	const base = "/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/"
	var port schemas.Port
	if err := json.Unmarshal(resources[base+"1"], &port); err != nil {
		t.Fatal(err)
	}
	want := []struct {
		technology       string
		capable, enabled bool
	}{{"Ethernet", true, false}, {"", false, false}, {"Ethernet", false, true}, {"FibreChannel", false, false}}
	if len(port.LinkConfiguration) != len(want) {
		t.Fatalf("got %d rows, want %d", len(port.LinkConfiguration), len(want))
	}
	for i, row := range port.LinkConfiguration {
		w := want[i]
		if string(row.LinkNetworkTechnology) != w.technology || row.AutoSpeedNegotiationCapable != w.capable || row.AutoSpeedNegotiationEnabled != w.enabled {
			t.Errorf("row %d: got %q, %t, %t", i, row.LinkNetworkTechnology, row.AutoSpeedNegotiationCapable, row.AutoSpeedNegotiationEnabled)
		}
	}
	var empty schemas.Port
	if err := json.Unmarshal(resources[base+"2"], &empty); err != nil {
		t.Fatal(err)
	}
	if empty.LinkConfiguration == nil || len(empty.LinkConfiguration) != 0 {
		t.Fatal("expected a reported empty list")
	}
}

func TestSavedPortConfiguredNetworkLinks(t *testing.T) {
	resources := savedPortCapabilityResources(t)
	var port schemas.Port
	if err := json.Unmarshal(resources["/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1"], &port); err != nil {
		t.Fatal(err)
	}
	rows := port.LinkConfiguration
	if len(rows) != 4 || rows[0].LinkNetworkTechnology != "Ethernet" || rows[2].LinkNetworkTechnology != "Ethernet" {
		t.Fatal("expected four rows with repeated Ethernet technology")
	}
	if rows[1].ConfiguredNetworkLinks != nil || rows[2].ConfiguredNetworkLinks == nil || len(rows[2].ConfiguredNetworkLinks) != 0 || rows[3].ConfiguredNetworkLinks != nil {
		t.Fatal("expected nil, empty and nil configured link slices")
	}
	pairs := rows[0].ConfiguredNetworkLinks
	want := []string{`[2.5,4]`, `[null,null]`, `[null,1]`, `[10,2]`}
	if len(pairs) != len(want) {
		t.Fatalf("got %d pairs, want %d", len(pairs), len(want))
	}
	for i, pair := range pairs {
		got, err := json.Marshal([]any{pair.ConfiguredLinkSpeedGbps, pair.ConfiguredWidth})
		if err != nil || string(got) != want[i] {
			t.Errorf("pair %d: got %s (%v), want %s", i, got, err, want[i])
		}
	}
}

func TestSavedPortPhysicalWidth(t *testing.T) {
	resources := savedPortCapabilityResources(t)
	var port schemas.Port
	if err := json.Unmarshal(resources["/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/1"], &port); err != nil {
		t.Fatal(err)
	}
	if port.Width == nil || *port.Width != 8 || port.CurrentSpeedGbps == nil || *port.CurrentSpeedGbps != 25 {
		t.Fatal("expected physical width 8 and current speed 25 Gbit/s")
	}
	if len(port.LinkConfiguration) == 0 || len(port.LinkConfiguration[0].ConfiguredNetworkLinks) == 0 {
		t.Fatal("expected a configured network link")
	}
	if width := port.LinkConfiguration[0].ConfiguredNetworkLinks[0].ConfiguredWidth; width == nil || *width != 4 {
		t.Fatal("expected configured width 4")
	}
	for _, tc := range []struct {
		body string
		want string
	}{
		{`{"Width":0}`, "0"},
		{`{"Width":9007199254740993}`, "9007199254740993"},
		{`{"Width":null}`, "null"},
		{`{"ConfiguredWidth":4,"CurrentSpeedGbps":25}`, "null"},
	} {
		var saved schemas.Port
		if err := json.Unmarshal([]byte(tc.body), &saved); err != nil {
			t.Fatal(err)
		}
		got, err := json.Marshal(saved.Width)
		if err != nil || string(got) != tc.want {
			t.Errorf("%s: Width = %s (%v), want %s", tc.body, got, err, tc.want)
		}
	}
}

func TestSavedPortFibreChannelConnectionType(t *testing.T) {
	resources := savedPortCapabilityResources(t)
	var port schemas.Port
	if err := json.Unmarshal(resources["/redfish/v1/Chassis/demo/NetworkAdapters/A/Ports/3"], &port); err != nil {
		t.Fatal(err)
	}
	if port.FibreChannel.PortConnectionType != schemas.NotConnectedPortConnectionType || port.LinkStatus != "LinkUp" || port.PortProtocol != schemas.FCProtocol {
		t.Fatal("expected the saved NotConnected, LinkUp and FC reports")
	}
	for _, tc := range []struct {
		body string
		want string
	}{
		{`{"PortConnectionType":"NPort"}`, ""},
		{`{"FibreChannel":null}`, ""},
		{`{"FibreChannel":{"PortConnectionType":null}}`, ""},
		{`{"FibreChannel":{"PortConnectionType":""}}`, ""},
		{`{"FibreChannel":{"PortConnectionType":"ExtenderFabric"}}`, "ExtenderFabric"},
		{`{"PortConnectionType":"FPort","FibreChannel":{"PortConnectionType":" FutureFC "}}`, " FutureFC "},
	} {
		var saved schemas.Port
		if err := json.Unmarshal([]byte(tc.body), &saved); err != nil {
			t.Fatal(err)
		}
		if got := string(saved.FibreChannel.PortConnectionType); got != tc.want {
			t.Errorf("%s: got %q, want %q", tc.body, got, tc.want)
		}
	}
}
