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

func TestChassisLeakDetectorInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const detectors = rack + "/CoolingSafety/current"
	const next = detectors + "?$skiptoken=opaque"
	const first, missing, last = detectors + "/return", detectors + "/unavailable", detectors + "/inlet"
	const current, voltage = rack + "/Sensors/leak-current", rack + "/Sensors/leak-voltage"
	inlet := `{"Id":"inlet","LeakDetectorType":"FloatSwitch","DetectorState":"Unavailable","Enabled":false,"Voltage":null,"Status":{"Health":"OK"}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"LeakDetectors":{"@odata.id":%q},"ThermalSubsystem":{"@odata.id":%q}}`, detectors, rack+"/ThermalSubsystem")),
		detectors: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"return","LeakDetectorType":"Moisture","DetectorState":"Warning","Enabled":true,
		  "Manufacturer":"Demo vendor","Model":"Demo detector","PartNumber":"DEMO-LD",
		  "SKU":"DEMO-LD-SKU","SparePartNumber":"DEMO-LD-SP","SerialNumber":"SYNTHETIC-LD-B",
		  "PhysicalContext":"LiquidOutlet","PhysicalSubContext":"Output","SensingFrequency":0.25,
		  "CurrentAmps":{"Reading":0.125,"DataSourceUri":%q},"Voltage":{"Reading":5,"DataSourceUri":%q},
		  "Status":{"Health":"Warning"}
		}`, current, voltage)),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		last:    driveVolumeReply(http.StatusOK, inlet, inlet),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	items, err := chassis.LeakDetectors()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one unavailable detector keyed by URI: %v", err)
	}
	if len(items) != 2 || items[0].ID != "return" || items[1].ID != "inlet" {
		t.Fatalf("unexpected detector order: %+v", items)
	}
	outlet, in := items[0], items[1]
	if !outlet.Enabled || outlet.DetectorState != "Warning" || outlet.LeakDetectorType != "Moisture" ||
		outlet.Model != "Demo detector" || outlet.Manufacturer != "Demo vendor" || outlet.PartNumber != "DEMO-LD" ||
		outlet.SKU != "DEMO-LD-SKU" || outlet.SparePartNumber != "DEMO-LD-SP" || outlet.SerialNumber != "SYNTHETIC-LD-B" ||
		outlet.PhysicalContext != "LiquidOutlet" || outlet.PhysicalSubContext != "Output" || outlet.Status.Health != "Warning" ||
		outlet.SensingFrequency == nil || *outlet.SensingFrequency != 0.25 ||
		outlet.CurrentAmps.Reading == nil || *outlet.CurrentAmps.Reading != 0.125 || outlet.CurrentAmps.DataSourceURI != current ||
		outlet.Voltage.Reading == nil || *outlet.Voltage.Reading != 5 || outlet.Voltage.DataSourceURI != voltage ||
		in.Enabled || in.DetectorState != "Unavailable" || in.LeakDetectorType != "FloatSwitch" ||
		in.Voltage.Reading != nil || in.Status.Health != "OK" {
		t.Fatalf("unexpected reported detector observations: %+v %+v", outlet, in)
	}
	direct, err := schemas.GetLeakDetector(f, last)
	if err != nil || direct == nil || direct.ID != "inlet" {
		t.Fatalf("expected direct read: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{rack, detectors, next, first, missing, last, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}

func TestSavedLeakDetectorLocation(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/LeakDetectors/LD1"
	f := savedComputeFixture(t, "power-cooling-locations")
	detector, err := schemas.GetLeakDetector(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	part, placement := detector.Location.PartLocation, detector.Location.Placement
	if detector.UserLabel != "Drip tray A" || part.ServiceLabel != "LD-00" ||
		detector.Location.PartLocationContext != "Detector rail" ||
		part.LocationOrdinalValue == nil || *part.LocationOrdinalValue != 0 ||
		placement.RackOffset == nil || *placement.RackOffset != 0 || placement.RackOffsetUnits != "EIA_310" {
		t.Fatal("label or location differs from the selected leak detector")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedLeakDetectorReactionSettings(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/LeakDetectors/LD1"
	f := savedComputeFixture(t, "power-cooling-locations")
	detector, err := schemas.GetLeakDetector(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if detector.DetectorState != schemas.OKDetectorState ||
		detector.WarningReactionType != schemas.NoneReactionType ||
		detector.CriticalReactionType != schemas.GracefulShutdownReactionType ||
		detector.ReactionDelaySeconds != 0 {
		t.Fatal("state or configured reaction differs from the saved detector")
	}
	var saved struct{ ReactionDelaySeconds *int }
	if err := json.Unmarshal(detector.RawData, &saved); err != nil || saved.ReactionDelaySeconds == nil || *saved.ReactionDelaySeconds != 0 {
		t.Fatal("fixture must explicitly report a zero-second delay")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}
