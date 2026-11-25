package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCoolingLoopConnectorSides(t *testing.T) {
	const owner = "/redfish/v1/ThermalEquipment/plant/CoolingLoops/B"
	const primary, secondary = owner + "/SupplyPorts", owner + "/ReturnPorts"
	const next = primary + "?$skiptoken=second"
	const p0, p1, absent, s0 = primary + "/0", primary + "/1", primary + "/unavailable", secondary + "/0"
	const sensor = owner + "/Sensors/flow"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PrimaryCoolantConnectors":{"@odata.id":%q},"SecondaryCoolantConnectors":{"@odata.id":%q},"CoolingManagerURI":"https://cooling-manager.example.invalid"}`, primary, secondary)),
		primary:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, p0, absent, next)),
		next:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, p1)),
		secondary: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, s0)),
		p0:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","FlowLitersPerMinute":{"Reading":7.25,"DataSourceUri":%q},"HeatRemovedkW":{"Reading":1.5},"Status":{"Health":"OK"}}`, p0, sensor)),
		p1:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1","FlowLitersPerMinute":null}`, p1)),
		absent:    driveVolumeReply(http.StatusNotFound, `{}`),
		s0:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","FlowLitersPerMinute":{"Reading":0},"HeatRemovedkW":null,"Status":{"Health":"Warning"}}`, s0)),
	}}
	cooling, err := schemas.GetCoolingLoop(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	p, err := cooling.PrimaryCoolantConnectors()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound {
		t.Fatalf("expected only unavailable primary member by URI: %v", err)
	}
	if len(p) != 2 || p[0].ODataID != p0 || p[1].ODataID != p1 ||
		p[0].FlowLitersPerMinute.Reading == nil || *p[0].FlowLitersPerMinute.Reading != 7.25 ||
		p[0].FlowLitersPerMinute.DataSourceURI != sensor || p[1].FlowLitersPerMinute.Reading != nil {
		t.Fatalf("unexpected primary connectors: %+v", p)
	}
	firstCalls := slices.Clone(f.calls)
	expected := []string{owner, primary, next, p0, absent, p1}
	slices.Sort(firstCalls)
	slices.Sort(expected)
	if !slices.Equal(firstCalls, expected) {
		t.Fatalf("unexpected standalone primary reads: %v", f.calls)
	}
	s, err := cooling.SecondaryCoolantConnectors()
	if err != nil || len(s) != 1 || s[0].ODataID != s0 || s[0].ID != p[0].ID ||
		s[0].FlowLitersPerMinute.Reading == nil || *s[0].FlowLitersPerMinute.Reading != 0 ||
		s[0].HeatRemovedkW.Reading != nil || s[0].Status.Health != "Warning" {
		t.Fatalf("unexpected independent secondary connector: %+v %v", s, err)
	}
	if !slices.Equal(f.calls[len(firstCalls):], []string{secondary, s0}) {
		t.Fatalf("unexpected standalone secondary reads: %v", f.calls)
	}
}
