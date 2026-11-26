package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedConnectorCoolant(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B"
	f := savedComputeFixture(t, "power-cooling-locations")
	connector, err := schemas.GetCoolantConnector(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	c := connector.Coolant
	if c.CoolantType != schemas.DielectricCoolantType || c.ServiceHours == nil || *c.ServiceHours != 2.5 ||
		c.AdditivePercent != nil || c.DensityKgPerCubicMeter != nil || c.ServicedDate != "" {
		t.Fatalf("unexpected connector coolant: %+v", c)
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestReportedConnectorIdentity(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B"
	f := savedComputeFixture(t, "power-cooling-locations")
	b, err := schemas.GetCoolantConnector(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if b.Manufacturer != "Example Thermal" || b.Model != "CX-02" || b.PartNumber != "00042" ||
		b.SparePartNumber != "00910" || b.SerialNumber != "00000087" ||
		b.SKU != "00067-K" || !b.LocationIndicatorActive {
		t.Fatal("connector identity differs from the saved fixture")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestReportedConnectorReadingsAndRatings(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolantConnectors/B"
	f := savedComputeFixture(t, "power-cooling-locations")
	b, err := schemas.GetCoolantConnector(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"measured flow (L/min)", b.FlowLitersPerMinute.Reading, 8.25},
		{"rated flow (L/min)", b.RatedFlowLitersPerMinute, 16.5},
		{"pressure at rated flow (kPa)", b.RatedFlowPressurekPa, 135.75},
		{"rated maximum pressure (kPa)", b.RatedPressurekPa, 225.5},
		{"supply pressure (kPa)", b.SupplyPressurekPa.Reading, 121.5},
		{"return pressure (kPa)", b.ReturnPressurekPa.Reading, 100.25},
		{"supply temperature (C)", b.SupplyTemperatureCelsius.Reading, 0},
		{"return temperature (C)", b.ReturnTemperatureCelsius.Reading, 23.75},
		{"pressure delta (kPa)", b.DeltaPressurekPa.Reading, 18},
		{"temperature delta (C)", b.DeltaTemperatureCelsius.Reading, 7.5},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: got %v, want %g", tc.name, tc.got, tc.want)
		}
	}
	if b.SupplyPressurekPa.DataSourceURI != "/redfish/v1/Chassis/rack/Sensors/supply-pressure" ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected pressure source or reads: %q %v", b.SupplyPressurekPa.DataSourceURI, f.calls)
	}
}

func TestThermalSubsystemCoolantConnectorInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const thermal = rack + "/ThermalSubsystem"
	const connectors = thermal + "/LiquidConnections/current"
	const next = connectors + "?$skiptoken=next"
	const first, missing, last = connectors + "/B", connectors + "/unavailable", connectors + "/A"
	const sensor, manager, control = rack + "/Sensors/flow", "https://cooling-manager.example.invalid", rack + "/Controls/valve-position"
	aBody := `{"Id":"A","CoolantConnectorType":"Return","FlowLitersPerMinute":{"Reading":0},
	  "ValvePositionPercent":{"Reading":0},"DeltaTemperatureCelsius":null,"Status":{"Health":"Warning"}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalSubsystem":{"@odata.id":%q}}`, thermal)),
		thermal:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"CoolantConnectors":{"@odata.id":%q}}`, connectors)),
		connectors: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","CoolantConnectorType":"Pair","CoolingLoopName":"Loop demo",
		  "FlowLitersPerMinute":{"Reading":8.25,"DataSourceUri":%q},
		  "DeltaTemperatureCelsius":{"Reading":4.5},"DeltaPressurekPa":{"Reading":12.75},
		  "HeatRemovedkW":{"Reading":2.3},"ValvePositionPercent":{"Reading":64.5},
		  "CoolingManagerURI":%q,"ValvePositionControlPercent":{"SetPoint":70,"DataSourceUri":%q},
		  "Status":{"Health":"OK"}
		}`, sensor, manager, control)),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		last:    driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	subsystem, err := chassis.ThermalSubsystem()
	if err != nil {
		t.Fatal(err)
	}
	items, err := subsystem.CoolantConnectors()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected the missing connector URI: %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected connector order: %+v", items)
	}
	b, a := items[0], items[1]
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"flow", b.FlowLitersPerMinute.Reading, 8.25},
		{"temperature difference", b.DeltaTemperatureCelsius.Reading, 4.5},
		{"pressure difference", b.DeltaPressurekPa.Reading, 12.75},
		{"removed heat", b.HeatRemovedkW.Reading, 2.3},
		{"measured valve position", b.ValvePositionPercent.Reading, 64.5},
		{"zero flow", a.FlowLitersPerMinute.Reading, 0},
		{"zero valve position", a.ValvePositionPercent.Reading, 0},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected reported value %g", tc.name, tc.want)
		}
	}
	if b.CoolantConnectorType != "Pair" || b.CoolingLoopName != "Loop demo" || b.Status.Health != "OK" ||
		b.FlowLitersPerMinute.DataSourceURI != sensor || b.CoolingManagerURI != manager ||
		b.ValvePositionControlPercent.DataSourceURI != control ||
		a.CoolantConnectorType != "Return" || a.Status.Health != "Warning" || a.DeltaTemperatureCelsius.Reading != nil {
		t.Fatalf("unexpected selected connector observations: %+v %+v", b, a)
	}
	direct, err := schemas.GetCoolantConnector(f, last)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("expected direct connector read: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{rack, thermal, connectors, next, first, missing, last, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
