package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestThermalSubsystemLeakDetection(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const thermal = rack + "/ThermalSubsystem"
	const detection = thermal + "/Telemetry/leak-status"
	const detector, humidity = rack + "/LeakDetectors/return", rack + "/Sensors/humidity"
	payload := fmt.Sprintf(`{"Id":"status","Status":{"Health":"Warning"},"LeakDetectors":{"@odata.id":%q},
	  "LeakDetectorGroups":[
	    {"GroupName":"Loop return","Status":{"Health":"Warning"},
	     "HumidityPercent":{"Reading":42.25,"DataSourceUri":%q},"Detectors@odata.count":4,
	     "Detectors":[{"DetectorState":"Critical","DeviceName":"Return sensor","DataSourceUri":%q,
	       "PhysicalContext":"LiquidOutlet","PhysicalSubContext":"Output"},
	       {"DetectorState":"Unavailable","DeviceName":"Inlet detector"},{"DetectorState":null}]},
	    {"GroupName":"Unreported loop","HumidityPercent":null,"Detectors":[]}
	  ]}`, detection+"/LeakDetectors", humidity, detector)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalSubsystem":{"@odata.id":%q}}`, thermal)),
		thermal:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"LeakDetection":{"@odata.id":%q}}`, detection)),
		detection: driveVolumeReply(http.StatusOK, payload, payload),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	subsystem, err := chassis.ThermalSubsystem()
	if err != nil {
		t.Fatal(err)
	}
	got, err := subsystem.LeakDetection()
	if err != nil || got == nil || got.Status.Health != "Warning" || len(got.LeakDetectorGroups) != 2 {
		t.Fatalf("expected declared groups and reported status: %+v %v", got, err)
	}
	loop, unknown := got.LeakDetectorGroups[0], got.LeakDetectorGroups[1]
	if loop.GroupName != "Loop return" || loop.Status.Health != "Warning" ||
		loop.HumidityPercent.Reading == nil || *loop.HumidityPercent.Reading != 42.25 || loop.HumidityPercent.DataSourceURI != humidity ||
		loop.DetectorsCount != 4 || len(loop.Detectors) != 3 ||
		unknown.GroupName != "Unreported loop" || len(unknown.Detectors) != 0 || unknown.HumidityPercent.Reading != nil {
		t.Fatalf("unexpected reported group data: %+v %+v", loop, unknown)
	}
	first, second, third := loop.Detectors[0], loop.Detectors[1], loop.Detectors[2]
	if first.DetectorState != "Critical" || first.DeviceName != "Return sensor" ||
		first.PhysicalContext != "LiquidOutlet" || first.PhysicalSubContext != "Output" || first.DataSourceURI != detector ||
		second.DetectorState != "Unavailable" || third.DetectorState != "" {
		t.Fatalf("unexpected embedded detector data: %+v", loop.Detectors)
	}
	direct, err := schemas.GetLeakDetection(f, detection)
	if err != nil || direct == nil || direct.ID != got.ID {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{rack, thermal, detection, detection}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
