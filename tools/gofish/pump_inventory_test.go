package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSavedPumpAssetLocation(t *testing.T) {
	const uri = "/redfish/v1/ThermalEquipment/CDUs/U1/Pumps/P1"
	f := savedComputeFixture(t, "power-cooling-locations")
	pump, err := schemas.GetPump(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	part, placement := pump.Location.PartLocation, pump.Location.Placement
	if pump.AssetTag != "00073" || pump.UserLabel != "Pump A" || part.ServiceLabel != "P-00" ||
		pump.Location.PartLocationContext != "Pump drawer" ||
		part.LocationOrdinalValue == nil || *part.LocationOrdinalValue != 0 ||
		placement.RackOffset == nil || *placement.RackOffset != 0 || placement.RackOffsetUnits != "EIA_310" {
		t.Fatal("asset labels or location differ from the saved pump")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedPumpProductionAndIndicator(t *testing.T) {
	const uri = "/redfish/v1/ThermalEquipment/CDUs/U1/Pumps/P1"
	f := savedComputeFixture(t, "power-cooling-locations")
	pump, err := schemas.GetPump(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if pump.ProductionDate != "2024-02-29T06:07:08.1200-03:30" ||
		pump.Version != "0003-Rev.C" || pump.FirmwareVersion != "FW-7.2" || pump.LocationIndicatorActive {
		t.Fatal("saved pump production date, versions or indicator differ")
	}
	var presence struct{ LocationIndicatorActive *bool }
	if err := json.Unmarshal(pump.RawData, &presence); err != nil || presence.LocationIndicatorActive == nil || *presence.LocationIndicatorActive {
		t.Fatal("fixture must explicitly report an inactive indicator")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestThermalSubsystemPumpInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const thermal = rack + "/ThermalSubsystem"
	const pumps = thermal + "/CoolingPumps/current"
	const page2 = pumps + "?$skiptoken=next"
	const first, missing, last = pumps + "/B", pumps + "/unavailable", pumps + "/A"
	const pressure, speed, control = rack + "/Sensors/pump-pressure", rack + "/Sensors/pump-speed", rack + "/Controls/pump-speed"
	aBody := `{"Id":"A","PumpType":"Compressor","PumpSpeedPercent":{"Reading":0},"InletPressurekPa":null,"Status":{"Health":"Warning"}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalSubsystem":{"@odata.id":%q}}`, thermal)),
		thermal: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Pumps":{"@odata.id":%q}}`, pumps)),
		pumps:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, page2)),
		page2:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","PumpType":"Liquid","Manufacturer":"Demo vendor","Model":"Demo primary pump",
		  "PartNumber":"DEMO-PUMP","SparePartNumber":"DEMO-PUMP-SP","SerialNumber":"SYNTHETIC-PUMP-B",
		  "PhysicalContext":"CoolingSubsystem","FirmwareVersion":"2.2","ServiceHours":420.25,
		  "InletPressurekPa":{"Reading":156.25,"DataSourceUri":%q},
		  "PumpSpeedPercent":{"Reading":72.5,"SpeedRPM":1200,"DataSourceUri":%q},
		  "SpeedControlPercent":{"SetPoint":80,"DataSourceUri":%q},"Status":{"Health":"OK"}
		}`, pressure, speed, control)),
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
	items, err := subsystem.Pumps()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected missing pump URI: %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected pump results: %+v", items)
	}
	b, a := items[0], items[1]
	if b.PumpSpeedPercent.Reading == nil || *b.PumpSpeedPercent.Reading != 72.5 ||
		b.PumpSpeedPercent.SpeedRPM == nil || *b.PumpSpeedPercent.SpeedRPM != 1200 ||
		b.PumpSpeedPercent.DataSourceURI != speed ||
		b.InletPressurekPa.Reading == nil || *b.InletPressurekPa.Reading != 156.25 ||
		b.InletPressurekPa.DataSourceURI != pressure || b.ServiceHours == nil || *b.ServiceHours != 420.25 ||
		b.PumpType != "Liquid" || b.Manufacturer != "Demo vendor" || b.Model != "Demo primary pump" ||
		b.PartNumber != "DEMO-PUMP" || b.SparePartNumber != "DEMO-PUMP-SP" || b.SerialNumber != "SYNTHETIC-PUMP-B" ||
		b.PhysicalContext != "CoolingSubsystem" || b.FirmwareVersion != "2.2" || b.Status.Health != "OK" ||
		a.PumpSpeedPercent.Reading == nil || *a.PumpSpeedPercent.Reading != 0 ||
		a.PumpSpeedPercent.SpeedRPM != nil || a.InletPressurekPa.Reading != nil ||
		a.PumpType != "Compressor" || a.Status.Health != "Warning" {
		t.Fatalf("unexpected reported measurements or metadata: %+v %+v", b, a)
	}
	direct, err := schemas.GetPump(f, last)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("expected direct pump read: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{rack, thermal, pumps, page2, first, missing, last, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
