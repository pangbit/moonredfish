package main

import (
	"errors"
	"net/http"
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
