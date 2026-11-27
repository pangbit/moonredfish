package main

import (
	"encoding/json"
	"errors"
	"net/http"
	"os"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestNetworkAdapterPortCollections(t *testing.T) {
	const owner = "/redfish/v1/Chassis/enclosure/NetworkAdapters/basic"
	const legacy = owner + "/LegacySockets"
	const modern = owner + "/Ports"
	f := savedComputeFixture(t, "dimm-processors")
	f.routes[legacy+"/unavailable"] = driveVolumeReply(http.StatusNotFound, "{}")
	adapter, err := schemas.GetNetworkAdapter(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	rows, err := adapter.NetworkPorts()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[legacy+"/unavailable"]) != http.StatusNotFound {
		t.Fatalf("expected one legacy member 404: %v", err)
	}
	if len(rows) != 2 || rows[0].ID != "P9" || rows[1].ID != "P1" ||
		rows[0].PhysicalPortNumber != "09" || rows[1].PhysicalPortNumber != "01" ||
		rows[0].LinkStatus != schemas.DownNetworkPortLinkStatus || rows[1].LinkStatus != schemas.UpNetworkPortLinkStatus ||
		rows[0].CurrentLinkSpeedMbps == nil || *rows[0].CurrentLinkSpeedMbps != 0 ||
		rows[1].CurrentLinkSpeedMbps == nil || *rows[1].CurrentLinkSpeedMbps != 1000 {
		t.Fatalf("unexpected legacy port inventory: %+v", rows)
	}
	if rows[0].ActiveLinkTechnology != "" || rows[0].FlowControlConfiguration != "FuturePause" || rows[0].FlowControlStatus != "" {
		t.Fatal("unexpected technology or flow control defaults on P9")
	}
	if rows[1].ActiveLinkTechnology != schemas.EthernetLinkNetworkTechnology ||
		rows[1].FlowControlConfiguration != schemas.TXRXFlowControl || rows[1].FlowControlStatus != schemas.RXFlowControl {
		t.Fatal("unexpected configured technology, local setting or negotiated flow control on P1")
	}
	if rows[0].PortMaximumMTU == nil || *rows[0].PortMaximumMTU != 9000 || rows[1].PortMaximumMTU != nil {
		t.Fatal("unexpected maximum configurable MTU on the legacy ports")
	}
	if rows[0].MaxFrameSize == nil || *rows[0].MaxFrameSize != 9216 || !rows[0].SignalDetected ||
		rows[1].MaxFrameSize != nil || rows[1].SignalDetected {
		t.Fatal("unexpected legacy frame size or signal report")
	}
	capabilities := rows[0].SupportedLinkCapabilities
	if len(capabilities) != 2 || capabilities[0].LinkNetworkTechnology != "Ethernet" ||
		capabilities[1].LinkNetworkTechnology != "FibreChannel" || capabilities[1].CapableLinkSpeedMbps != nil ||
		rows[1].SupportedLinkCapabilities != nil {
		t.Fatal("unexpected legacy speed capability rows")
	}
	oldSpeeds := capabilities[0].CapableLinkSpeedMbps
	if len(oldSpeeds) != 2 || oldSpeeds[0] == nil || *oldSpeeds[0] != 1000 || oldSpeeds[1] == nil || *oldSpeeds[1] != 10000 {
		t.Fatal("unexpected advertised Mbps on the down legacy port")
	}
	reported := rows[0].Status
	if reported.State != schemas.EnabledState || reported.Health != schemas.OKHealth || reported.HealthRollup != schemas.WarningHealth {
		t.Fatal("expected the reported status on the down port")
	}
	if !slices.Equal(rows[0].AssociatedNetworkAddresses, []string{"02:00:00:00:aB:09", "02:00:00:00:0c:01", "02:00:00:00:aB:09"}) {
		t.Fatal("unexpected address order, spelling or multiplicity")
	}
	absent := rows[1].Status
	if absent.State != "" || absent.Health != "" || absent.HealthRollup != "" || rows[1].AssociatedNetworkAddresses != nil {
		t.Fatal("expected unreported status and addresses on the up port")
	}
	want := []string{owner, legacy, legacy + "?cursor=next", legacy + "/P9", legacy + "/unavailable", legacy + "/P1"}
	slices.Sort(f.calls)
	slices.Sort(want)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("legacy reads = %v, want %v", f.calls, want)
	}
	f.calls = nil
	ports, err := adapter.Ports()
	if err != nil || len(ports) != 1 || ports[0].ID != "P1" || ports[0].CurrentSpeedGbps == nil || *ports[0].CurrentSpeedGbps != 2.5 ||
		!slices.Equal(f.calls, []string{modern, modern + "/P1"}) {
		t.Fatalf("unexpected modern inventory: %v, %v, reads %v", ports, err, f.calls)
	}
	configs := ports[0].LinkConfiguration
	if len(configs) != 2 || configs[0].LinkNetworkTechnology != "Ethernet" || configs[1].LinkNetworkTechnology != "InfiniBand" ||
		configs[1].CapableLinkSpeedGbps == nil || len(configs[1].CapableLinkSpeedGbps) != 0 {
		t.Fatal("unexpected modern speed capability rows")
	}
	speeds := configs[0].CapableLinkSpeedGbps
	if len(speeds) != 3 {
		t.Fatalf("expected three modern speeds, got %d", len(speeds))
	}
	for i, want := range []float64{1, 2.5, 10} {
		if speeds[i] == nil || *speeds[i] != want {
			t.Fatalf("unexpected capable Gbps at %d", i)
		}
	}
}

func TestModernPortReportedState(t *testing.T) {
	const adapters = "/redfish/v1/Chassis/enclosure/NetworkAdapters/"
	p1, p2 := adapters+"basic/Ports/P1", adapters+"peer/Ports/P2"
	f := savedComputeFixture(t, "dimm-processors")
	a, err := schemas.GetPort(f, p1)
	if err != nil {
		t.Fatal(err)
	}
	if a.MaxSpeedGbps == nil || *a.MaxSpeedGbps != 12.5 || a.CurrentSpeedGbps == nil || *a.CurrentSpeedGbps != 2.5 {
		t.Fatal("unexpected maximum or current speed on P1")
	}
	if a.MaxFrameSize == nil || *a.MaxFrameSize != 4096 || a.SignalDetected {
		t.Fatal("unexpected frame size or Go default for a null signal report on P1")
	}
	if a.ID != "P1" || a.PortID != "port-only-07" || a.PortMedium != schemas.OpticalPortMedium || a.PortProtocol != schemas.NVMeOverFabricsProtocol {
		t.Fatal("unexpected physical port identifier, medium or protocol on P1")
	}
	if a.LinkState != schemas.EnabledLinkState || a.LinkStatus != schemas.LinkUpPortLinkStatus ||
		a.LinkNetworkTechnology != schemas.InfiniBandLinkNetworkTechnology || a.Status.State != schemas.UpdatingState ||
		a.Status.Health != schemas.WarningHealth || a.Status.HealthRollup != schemas.CriticalHealth {
		t.Fatal("unexpected administrative, observed, technology or health fields on P1")
	}
	b, err := schemas.GetPort(f, p2)
	if err != nil {
		t.Fatal(err)
	}
	if b.MaxSpeedGbps != nil {
		t.Fatal("expected a nil maximum speed on P2 despite its speed capability")
	}
	if b.MaxFrameSize != nil || b.SignalDetected {
		t.Fatal("unexpected frame size or explicit signal report on P2")
	}
	if b.ID != "P2" || b.PortID != "0007" || b.PortMedium != "" || b.PortProtocol != "FutureFabric" {
		t.Fatal("unexpected physical port identifier, medium or protocol on P2")
	}
	if b.LinkState != "" || b.LinkStatus != "FutureLinkReport" || b.LinkNetworkTechnology != "" ||
		b.Status.State != "" || b.Status.Health != "FutureHealth" || b.Status.HealthRollup != "" ||
		len(b.LinkConfiguration) != 1 || b.LinkConfiguration[0].LinkNetworkTechnology != schemas.EthernetLinkNetworkTechnology {
		t.Fatal("unexpected open strings or Go defaults on P2")
	}
	if !slices.Equal(f.calls, []string{p1, p2}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestNetworkAdapterPortCollectionAbsence(t *testing.T) {
	const owner = "/redfish/v1/Chassis/enclosure/NetworkAdapters/basic"
	for _, tc := range []struct {
		name, body string
		readLegacy bool
	}{
		{"modern only", `{"Ports":{"@odata.id":"/redfish/v1/Adapters/A/Ports"}}`, true},
		{"legacy null", `{"NetworkPorts":null,"Ports":{"@odata.id":"/redfish/v1/Adapters/A/Ports"}}`, true},
		{"legacy only", `{"NetworkPorts":{"@odata.id":"/redfish/v1/Adapters/A/LegacySockets"}}`, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{owner: driveVolumeReply(http.StatusOK, tc.body)}}
			adapter, err := schemas.GetNetworkAdapter(f, owner)
			if err != nil {
				t.Fatal(err)
			}
			if tc.readLegacy {
				if ports, err := adapter.NetworkPorts(); err != nil || ports != nil {
					t.Fatalf("legacy: %v, %v", ports, err)
				}
			} else {
				if ports, err := adapter.Ports(); err != nil || ports != nil {
					t.Fatalf("modern: %v, %v", ports, err)
				}
			}
			if !slices.Equal(f.calls, []string{owner}) {
				t.Fatalf("unexpected fallback: %v", f.calls)
			}
		})
	}
}

func savedPortCapabilityAdapters(t *testing.T) map[string]schemas.NetworkAdapter {
	t.Helper()
	data, err := os.ReadFile("../fixtures/adapter-port-capabilities.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct {
		Resources map[string]schemas.NetworkAdapter `json:"resources"`
	}
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	return archive.Resources
}

func TestSavedAdapterPortCapabilities(t *testing.T) {
	adapters := savedPortCapabilityAdapters(t)
	const base = "/redfish/v1/Chassis/demo/NetworkAdapters/"
	for _, tc := range []struct {
		id   string
		want string
	}{
		{"A", `[false,0,2,8,16,4]`},
		{"B", `[false,null,null,null,0,null]`},
	} {
		adapter, ok := adapters[base+tc.id]
		if !ok {
			t.Fatalf("missing adapter %s", tc.id)
		}
		a, s := adapter.PortAggregation, adapter.PortSplitting
		got, err := json.Marshal([...]any{a.AggregationEnabled, a.ConfiguredAggregatedPorts,
			a.ConfiguredPhysicalPortsPerAggregation, a.TotalPhysicalPorts, s.MaximumSubports, s.MaximumSubportsPerPort})
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != tc.want {
			t.Errorf("adapter %s: got %s, want %s", tc.id, got, tc.want)
		}
	}
}

func TestSavedAdapterControllerCounts(t *testing.T) {
	adapters := savedPortCapabilityAdapters(t)
	const base = "/redfish/v1/Chassis/demo/NetworkAdapters/"
	rows := adapters[base+"A"].Controllers
	want := []string{`["02.10",2,0]`, `["",null,null]`, `["",null,null]`, `["",0,null]`, `["",null,null]`}
	if len(rows) != len(want) {
		t.Fatalf("controller rows: got %d, want %d", len(rows), len(want))
	}
	for i, row := range rows {
		caps := row.ControllerCapabilities
		got, err := json.Marshal([...]any{row.FirmwarePackageVersion, caps.NetworkPortCount, caps.NetworkDeviceFunctionCount})
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != want[i] {
			t.Errorf("controller %d: got %s, want %s", i, got, want[i])
		}
	}
	if empty := adapters[base+"B"].Controllers; empty == nil || len(empty) != 0 {
		t.Fatal("expected an explicit empty controller array")
	}
}

func TestSavedAdapterSKUAndLLDP(t *testing.T) {
	adapters := savedPortCapabilityAdapters(t)
	const base = "/redfish/v1/Chassis/demo/NetworkAdapters/"
	a, ok := adapters[base+"A"]
	if !ok || a.SKU != "00-A07 " || a.LLDPEnabled {
		t.Fatal("expected the saved SKU text and disabled adapter LLDP flag")
	}
	b, ok := adapters[base+"B"]
	if !ok || b.SKU != "" || b.LLDPEnabled {
		t.Fatal("unexpected Go zero values for a null SKU and omitted LLDP flag")
	}
	var enabled schemas.NetworkAdapter
	if err := json.Unmarshal([]byte(`{"SKU":"","LLDPEnabled":true}`), &enabled); err != nil {
		t.Fatal(err)
	}
	if enabled.SKU != "" || !enabled.LLDPEnabled {
		t.Fatal("expected an empty SKU and an enabled LLDP flag")
	}
}

// Decode the same declarations using the link types in ControllerLinks.UnmarshalJSON.
// GoFish v0.27.0's embedded Controllers struct does not expose its Links property.
func TestSavedControllerFirmwareDeclarations(t *testing.T) {
	data, err := os.ReadFile("../fixtures/adapter-controller-firmware.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	body := archive.Resources["/redfish/v1/Chassis/demo/NetworkAdapters/A"]
	var adapter schemas.NetworkAdapter
	var saved struct {
		Controllers []struct {
			Links struct {
				ActiveSoftwareImage schemas.Link
				SoftwareImages      schemas.Links
			}
		}
	}
	if err := json.Unmarshal(body, &adapter); err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(body, &saved); err != nil {
		t.Fatal(err)
	}
	const base = "/redfish/v1/UpdateService/FirmwareInventory/"
	if len(adapter.Controllers) != 4 || len(saved.Controllers) != 4 {
		t.Fatal("expected four saved controller rows")
	}
	for i, want := range []string{base + "B", base + "A", "", ""} {
		if adapter.Controllers[i].FirmwarePackageVersion != "pkg-02" || saved.Controllers[i].Links.ActiveSoftwareImage.String() != want {
			t.Errorf("unexpected package or declared active image on row %d", i)
		}
	}
	if !slices.Equal(saved.Controllers[0].Links.SoftwareImages.ToStrings(), []string{base + "A", base + "B"}) ||
		!slices.Equal(saved.Controllers[2].Links.SoftwareImages.ToStrings(), []string{base + "A"}) {
		t.Fatal("unexpected associated image declarations")
	}
}
