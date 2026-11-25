package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerDistributionDeclaredFeedersAndSubfeeds(t *testing.T) {
	const owner = "/redfish/v1/PowerEquipment/site/Floor/B"
	const feeders, subfeeds = owner + "/FeederOutputs", owner + "/AuxiliaryOutputs"
	const next = feeders + "?$skiptoken=second"
	const b, missing, a, aux = feeders + "/B", feeders + "/unavailable", feeders + "/A", subfeeds + "/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Feeders":{"@odata.id":%q},"Subfeeds":{"@odata.id":%q},"Mains":{"@odata.id":%q},"Branches":{"@odata.id":%q}}`, feeders, subfeeds, owner+"/Inputs", owner+"/Branches")),
		feeders: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, missing, next)),
		next:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"B","CircuitType":"Feeder","NominalVoltage":"AC400V","RatedCurrentAmps":63,"Status":{"Health":"OK"},
			"CurrentAmps":{"Reading":12.5,"DataSourceUri":"/redfish/v1/PowerEquipment/Sensors/ignored"},
			"Actions":{"#Circuit.PowerControl":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}
		}`, b)),
		missing:  driveVolumeReply(http.StatusNotFound, `{}`),
		a:        driveVolumeReply(http.StatusOK, `{"Id":"A","RatedCurrentAmps":null}`),
		subfeeds: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, aux)),
		aux:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","CircuitType":"Subfeed","NominalVoltage":"AC230V","RatedCurrentAmps":0}`, aux)),
	}}
	unit, err := schemas.GetPowerDistribution(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := unit.Feeders()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" || items[0].ODataID != b ||
		items[0].CircuitType != "Feeder" || items[0].NominalVoltage != "AC400V" ||
		items[0].RatedCurrentAmps == nil || *items[0].RatedCurrentAmps != 63 ||
		items[0].Status.Health != "OK" || items[1].CircuitType != "" || items[1].RatedCurrentAmps != nil {
		t.Fatalf("unexpected advertised feeder inventory: %+v %v", items, err)
	}
	sub, err := unit.Subfeeds()
	if err != nil || len(sub) != 1 || sub[0].ODataID != aux || sub[0].ID != items[0].ID ||
		sub[0].CircuitType != "Subfeed" || sub[0].NominalVoltage != "AC230V" ||
		sub[0].RatedCurrentAmps == nil || *sub[0].RatedCurrentAmps != 0 {
		t.Fatalf("unexpected independent subfeed: %+v %v", sub, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, feeders, next, b, missing, a, subfeeds, aux}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected reads including any other circuit, sensor or action: %v", f.calls)
	}
}
