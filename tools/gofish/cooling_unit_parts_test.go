package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCoolingUnitDeclaredComponentCollections(t *testing.T) {
	const owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
	const filters, pumps, primary, secondary = owner + "/Strainers", owner + "/PumpRack", owner + "/Supply", owner + "/Return"
	const next, sensor = filters + "?$skiptoken=second", owner + "/Sensors/Speed"
	const first, absent, last = filters + "/B", filters + "/unavailable", filters + "/A"
	const pump, supply, ret = pumps + "/B", primary + "/0", secondary + "/0"
	collection := func(uri string) *schemas.TestClient {
		return driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, uri))
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Filters":{"@odata.id":%q},"Pumps":{"@odata.id":%q},"PrimaryCoolantConnectors":{"@odata.id":%q},"SecondaryCoolantConnectors":{"@odata.id":%q},
			"Reservoirs":{"@odata.id":"/redfish/v1/Reservoirs/ignored"},"Actions":{"#CoolingUnit.SetMode":{"target":"/redfish/v1/Actions/ignored"}}
		}`, filters, pumps, primary, secondary)),
		filters:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, absent, next)),
		next:      collection(last),
		first:     driveVolumeReply(http.StatusOK, `{"Id":"B","RatedServiceHours":4000}`),
		absent:    driveVolumeReply(http.StatusNotFound, `{}`),
		last:      driveVolumeReply(http.StatusOK, `{"Id":"A","RatedServiceHours":null}`),
		pumps:     collection(pump),
		pump:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"B","PumpSpeedPercent":{"Reading":35,"DataSourceUri":%q}}`, sensor)),
		primary:   collection(supply),
		supply:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","FlowLitersPerMinute":{"Reading":7.25}}`, supply)),
		secondary: collection(ret),
		ret:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","FlowLitersPerMinute":{"Reading":0}}`, ret)),
	}}
	unit, err := schemas.GetCoolingUnit(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	fs, err := unit.Filters()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound {
		t.Fatalf("expected 404 filter by URI: %v", err)
	}
	if len(fs) != 2 || fs[0].ID != "B" || fs[1].ID != "A" || fs[0].RatedServiceHours == nil ||
		*fs[0].RatedServiceHours != 4000 || fs[1].RatedServiceHours != nil {
		t.Fatalf("unexpected paginated unit filters: %+v", fs)
	}
	firstReads := slices.Clone(f.calls)
	expected := []string{owner, filters, next, first, absent, last}
	slices.Sort(firstReads)
	slices.Sort(expected)
	if !slices.Equal(firstReads, expected) {
		t.Fatalf("unexpected requests from the filter collection: %v", f.calls)
	}
	ps, err := unit.Pumps()
	if err != nil || len(ps) != 1 || ps[0].PumpSpeedPercent.Reading == nil ||
		*ps[0].PumpSpeedPercent.Reading != 35 || ps[0].PumpSpeedPercent.DataSourceURI != sensor {
		t.Fatalf("unexpected pumps: %+v %v", ps, err)
	}
	for _, expected := range []struct {
		list func() ([]*schemas.CoolantConnector, error)
		uri  string
		flow float64
	}{
		{unit.PrimaryCoolantConnectors, supply, 7.25},
		{unit.SecondaryCoolantConnectors, ret, 0},
	} {
		ports, err := expected.list()
		if err != nil || len(ports) != 1 || ports[0].ODataID != expected.uri || ports[0].ID != "0" ||
			ports[0].FlowLitersPerMinute.Reading == nil || *ports[0].FlowLitersPerMinute.Reading != expected.flow {
			t.Fatalf("unexpected connector side: %+v %v", ports, err)
		}
	}
	if !slices.Equal(f.calls[len(firstReads):], []string{pumps, pump, primary, supply, secondary, ret}) {
		t.Fatalf("unexpected component GETs: %v", f.calls)
	}
}
