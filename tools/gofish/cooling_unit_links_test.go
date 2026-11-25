package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestCoolingUnitDeclaredSingletons(t *testing.T) {
	const owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B"
	const assembly, metrics, leak = owner + "/Parts/catalog", owner + "/Telemetry/live", owner + "/Telemetry/spill"
	const sensor, detector, image = owner + "/Sensors/temperature", owner + "/LeakDetectors/tray", assembly + "/drawing"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","Assembly":{"@odata.id":%q},"EnvironmentMetrics":{"@odata.id":%q,"Id":"live","TemperatureCelsius":{"Reading":21.5,"DataSourceUri":%q}},
			"LeakDetection":{"@odata.id":%q},"Links":{"Chassis":[{"@odata.id":"/redfish/v1/Chassis/other"}]}
		}`, assembly, metrics, sensor, leak)),
		assembly: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Assemblies":[{"MemberId":"0","Model":"Demo liquid module FRU","BinaryDataURI":%q}]}`, image)),
		metrics:  driveVolumeReply(http.StatusOK, `{"Id":"live","TemperatureCelsius":{"Reading":22}}`),
		leak: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"LeakDetectorGroups":[{"GroupName":"Liquid module tray","Detectors":[{"DetectorState":"OK","DataSourceUri":%q}],"Status":{"Health":"Warning"}}],"Status":{"Health":"OK"}
		}`, detector)),
	}}
	unit, err := schemas.GetCoolingUnit(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	inline, err := unit.EnvironmentMetrics()
	if err != nil || inline == nil || inline.TemperatureCelsius.Reading == nil ||
		*inline.TemperatureCelsius.Reading != 21.5 || inline.TemperatureCelsius.DataSourceURI != sensor ||
		!slices.Equal(f.calls, []string{owner}) {
		t.Fatalf("expected expanded owner-specific environment data, no fetch: %+v %v %v", inline, err, f.calls)
	}
	parts, err := unit.Assembly()
	if err != nil || parts == nil || len(parts.Assemblies) != 1 ||
		parts.Assemblies[0].Model != "Demo liquid module FRU" || parts.Assemblies[0].BinaryDataURI != image {
		t.Fatalf("expected advertised unit part metadata: %+v %v", parts, err)
	}
	summary, err := unit.LeakDetection()
	if err != nil || summary == nil || summary.Status.Health != "OK" || len(summary.LeakDetectorGroups) != 1 {
		t.Fatalf("expected unit leak detection summary: %+v %v", summary, err)
	}
	group := summary.LeakDetectorGroups[0]
	if group.GroupName != "Liquid module tray" || group.Status.Health != "Warning" ||
		len(group.Detectors) != 1 || group.Detectors[0].DetectorState != "OK" || group.Detectors[0].DataSourceURI != detector {
		t.Fatalf("expected reported rather than inferred group health: %+v", group)
	}
	live, err := unit.EnvironmentMetrics()
	if err != nil || live == nil || live.TemperatureCelsius.Reading == nil || *live.TemperatureCelsius.Reading != 22 {
		t.Fatalf("expected linked owner-specific metrics after inline first use: %+v %v", live, err)
	}
	if !slices.Equal(f.calls, []string{owner, assembly, leak, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
