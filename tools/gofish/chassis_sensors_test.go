package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestSavedSensorCalibration(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.Reading == nil || *sensor.Reading != 23.5 || sensor.ReadingUnits != "Cel" ||
		sensor.Calibration == nil || *sensor.Calibration != -0.75 ||
		sensor.CalibrationTime != "2024-05-17T09:08:07.0040-03:30" {
		t.Fatal("reported reading, calibration offset or calibration time differs from the saved sensor")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorReadingTimeAndRange(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.ReadingTime != "2024-06-03T18:01:02.1200+05:45" ||
		sensor.ReadingRangeMin == nil || *sensor.ReadingRangeMin != -40.5 ||
		sensor.ReadingRangeMax == nil || *sensor.ReadingRangeMax != 85.75 ||
		sensor.Reading == nil || *sensor.Reading != 23.5 || sensor.ReadingUnits != "Cel" {
		t.Fatal("sensor time, reading or range differs from the saved fixture")
	}
	if sensor.ReadingAccuracy == nil || *sensor.ReadingAccuracy != 0.25 ||
		sensor.Precision == nil || *sensor.Precision != 3 ||
		sensor.ReadingBasis != schemas.DeltaReadingBasisType ||
		sensor.Accuracy == nil || *sensor.Accuracy != 4.5 {
		t.Fatal("sensor accuracy, precision or basis differs from the saved fixture")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorThresholds(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	thresholds := sensor.Thresholds
	critical := thresholds.UpperCritical
	if critical.Activation != schemas.DisabledThresholdActivation || critical.DwellTime != "PT1.250S" ||
		critical.HysteresisDuration != "PT2.500S" || critical.HysteresisReading == nil || *critical.HysteresisReading != -1.75 {
		t.Fatal("upper critical threshold metadata differs from the saved entry")
	}
	lowerUser := thresholds.LowerCriticalUser
	if lowerUser.Activation != schemas.DecreasingThresholdActivation ||
		lowerUser.HysteresisReading == nil || *lowerUser.HysteresisReading != 0 {
		t.Fatal("lower user threshold metadata differs from the saved entry")
	}
	for _, tc := range []struct {
		name string
		got  *float64
		want float64
	}{
		{"LowerCaution", thresholds.LowerCaution.Reading, 8},
		{"LowerCautionUser", thresholds.LowerCautionUser.Reading, 9.5},
		{"LowerCritical", thresholds.LowerCritical.Reading, 5},
		{"LowerCriticalUser", thresholds.LowerCriticalUser.Reading, 6},
		{"LowerFatal", thresholds.LowerFatal.Reading, 0},
		{"UpperCaution", thresholds.UpperCaution.Reading, 60},
		{"UpperCautionUser", thresholds.UpperCautionUser.Reading, 59.5},
		{"UpperCritical", thresholds.UpperCritical.Reading, 70},
		{"UpperCriticalUser", thresholds.UpperCriticalUser.Reading, 68.5},
		{"UpperFatal", thresholds.UpperFatal.Reading, 74.5},
	} {
		if tc.got == nil || *tc.got != tc.want {
			t.Errorf("%s: expected %g from the saved threshold", tc.name, tc.want)
		}
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorOperatingLimits(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.MinAllowableOperatingValue == nil || *sensor.MinAllowableOperatingValue != -5.5 ||
		sensor.MaxAllowableOperatingValue == nil || *sensor.MaxAllowableOperatingValue != 76.25 ||
		sensor.AdjustedMinAllowableOperatingValue == nil || *sensor.AdjustedMinAllowableOperatingValue != -1.25 ||
		sensor.AdjustedMaxAllowableOperatingValue == nil || *sensor.AdjustedMaxAllowableOperatingValue != 72.5 {
		t.Fatal("reported equipment limits differ from the saved sensor")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorSampling(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.SensingFrequency == nil || *sensor.SensingFrequency != 2.5 ||
		sensor.SensingInterval != "PT0.750S" || sensor.Implementation != schemas.PhysicalSensorImplementationType {
		t.Fatal("sampling fields differ from the saved sensor")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorAveraging(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.Reading == nil || *sensor.Reading != 23.5 || sensor.ReadingUnits != "Cel" ||
		sensor.AverageReading == nil || *sensor.AverageReading != 21.75 ||
		sensor.AveragingInterval != "PT1M30.500S" || !sensor.AveragingIntervalAchieved {
		t.Fatal("sensor readings or averaging interval differ from the saved fixture")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorHistoricalExtrema(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/ambient-sample"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.PeakReading == nil || *sensor.PeakReading != 35 ||
		sensor.PeakReadingTime != "2024-06-03T12:00:00Z" ||
		sensor.LowestReading == nil || *sensor.LowestReading != 12 ||
		sensor.LowestReadingTime != "2024-06-03T06:01:02.0500-03:30" {
		t.Fatal("historical sensor extrema or timestamps differ from the saved fixture")
	}
	if sensor.PeakIntervalReading == nil || *sensor.PeakIntervalReading != 25.75 ||
		sensor.LowestIntervalReading == nil || *sensor.LowestIntervalReading != 19.25 {
		t.Fatal("averaging interval extrema differ from the saved fixture")
	}
	if sensor.SensorResetTime != "2024-06-02T22:10:11.0400-03:30" {
		t.Fatalf("unexpected sensor reset timestamp: %q", sensor.SensorResetTime)
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorLifetime(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/metered-energy"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.ReadingType != schemas.EnergykWhReadingType || sensor.ReadingUnits != "kW.h" ||
		sensor.Reading == nil || *sensor.Reading != 12.5 ||
		sensor.LifetimeReading == nil || *sensor.LifetimeReading != 4832.75 ||
		sensor.LifetimeStartDateTime != "2023-01-17T06:07:08.0120-03:30" ||
		sensor.SensorResetTime != "2024-06-01T08:30:00Z" {
		t.Fatal("energy readings or timestamps differ from the saved sensor")
	}
	if sensor.ApparentkVAh == nil || *sensor.ApparentkVAh != 15.625 ||
		sensor.ReactivekVARh == nil || *sensor.ReactivekVARh != -9.375 {
		t.Fatal("apparent or reactive energy differs from the saved sensor")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorACPower(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/input-power"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.ReadingType != schemas.PowerReadingType || sensor.ReadingUnits != "W" ||
		sensor.Reading == nil || *sensor.Reading != 80.4 ||
		sensor.ApparentVA == nil || *sensor.ApparentVA != 100.5 ||
		sensor.ReactiveVAR == nil || *sensor.ReactiveVAR != 60.3 ||
		sensor.PowerFactor == nil || *sensor.PowerFactor != 0.8 ||
		sensor.PhaseAngleDegrees == nil || *sensor.PhaseAngleDegrees != -36.875 {
		t.Fatal("power readings differ from the saved sensor")
	}
	if sensor.LoadPercent == nil || *sensor.LoadPercent != 32.5 ||
		sensor.Accuracy == nil || *sensor.Accuracy != 1.75 ||
		sensor.ReadingAccuracy == nil || *sensor.ReadingAccuracy != 0.4 ||
		sensor.RelatedItemCount != 3 {
		t.Fatal("power utilization, accuracy or reported related item count differs from the archive")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorCurrentWaveform(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/input-current"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.ReadingType != schemas.CurrentReadingType || sensor.ReadingUnits != "A" ||
		sensor.ElectricalContext != schemas.Line2ToNeutralElectricalContext ||
		sensor.VoltageType != schemas.ACSensorVoltageType ||
		sensor.Reading == nil || *sensor.Reading != 4.25 ||
		sensor.THDPercent == nil || *sensor.THDPercent != 3.75 ||
		sensor.CrestFactor == nil || *sensor.CrestFactor != 1.65 {
		t.Fatal("current waveform readings differ from the saved sensor")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorGroupAndSpeed(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/fan-bank"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if !sensor.Enabled || sensor.Implementation != schemas.SynthesizedImplementationType ||
		sensor.Reading == nil || *sensor.Reading != 37.5 || sensor.ReadingUnits != "%" ||
		sensor.SpeedRPM == nil || *sensor.SpeedRPM != 1425.5 ||
		sensor.SensorGroup.GroupName != "Fan inputs" || sensor.SensorGroup.Status.Health != schemas.WarningHealth ||
		sensor.Status.Health != schemas.OKHealth {
		t.Fatal("sensor group, speed or status differs from the saved fan bank")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorAssetIdentifiers(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/input-current"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.Manufacturer != "Example Instruments" || sensor.Model != "T-Probe 02" ||
		sensor.PartNumber != "00042-P" || sensor.SparePartNumber != "00042-S" ||
		sensor.SKU != "0004207" || sensor.SerialNumber != "000007-DEMO" {
		t.Fatal("sensor asset identifiers differ from the selected synthetic record")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSensorPhysicalContext(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Sensors/input-current"
	f := savedComputeFixture(t, "power-cooling-locations")
	sensor, err := schemas.GetSensor(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if sensor.PhysicalContext != schemas.PowerSupplyPhysicalContext ||
		sensor.PhysicalSubContext != schemas.InputPhysicalSubContext ||
		sensor.Name != "Assignable current probe" || sensor.UserLabel != "Feed B" ||
		sensor.ElectricalContext != schemas.Line2ToNeutralElectricalContext {
		t.Fatal("sensor measurement context, label or identity differs from the saved record")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestChassisEnvironmentSensors(t *testing.T) {
	const owners = "/redfish/v1/Chassis"
	const chassis = owners + "/rack-4"
	const page = chassis + "/Sensors"
	samples := []struct{ id, kind, unit, reading, health string }{
		{"inlet", "Temperature", "Cel", "23.5", "OK"}, {"exhaust", "Temperature", "Cel", "31", "OK"},
		{"fan", "Rotational", "{rev}/min", "0", "Warning"}, {"power", "Power", "W", "182.75", "OK"},
		{"outlet", "Temperature", "Cel", "null", ""}, {"board", "Temperature", "Cel", "", ""},
	}
	for _, scenario := range []string{"all_readable", "member_404"} {
		t.Run(scenario, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
				schemas.DefaultServiceRoot: driveVolumeReply(200, fmt.Sprintf(`{"Chassis":{"@odata.id":%q}}`, owners)),
				owners:                     driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, chassis)),
				chassis:                    driveVolumeReply(200, fmt.Sprintf(`{"Id":"rack-4","Status":{"State":"Enabled","Health":"OK","HealthRollup":"Warning"},"Sensors":{"@odata.id":%q},"Thermal":{"@odata.id":%q},"Power":{"@odata.id":%q}}`, page, chassis+"/Thermal", chassis+"/Power")),
			}}
			var members []map[string]string
			wantGETs := []string{schemas.DefaultServiceRoot, owners, chassis, page}
			for _, sample := range samples {
				uri := page + "/" + sample.id
				members = append(members, map[string]string{"@odata.id": uri})
				wantGETs = append(wantGETs, uri)
				body := map[string]any{"Id": sample.id, "ReadingType": sample.kind, "ReadingUnits": sample.unit}
				if sample.reading != "" {
					body["Reading"] = json.RawMessage(sample.reading)
				}
				if sample.health != "" {
					body["Status"] = map[string]string{"Health": sample.health}
				} else if sample.id == "outlet" {
					body["Status"] = map[string]string{"State": "UnavailableOffline"}
				}
				data, err := json.Marshal(body)
				if err != nil {
					t.Fatal(err)
				}
				if scenario == "member_404" && sample.id == "exhaust" {
					f.routes[uri] = driveVolumeReply(404, `{}`)
				} else {
					f.routes[uri] = driveVolumeReply(200, string(data))
				}
			}
			body, err := json.Marshal(map[string]any{"Members": members})
			if err != nil {
				t.Fatal(err)
			}
			f.routes[page] = driveVolumeReply(200, string(body))
			root, err := gofish.ServiceRoot(f)
			if err != nil {
				t.Fatal(err)
			}
			all, err := root.Chassis()
			if err != nil || len(all) != 1 || all[0].ID != "rack-4" || all[0].Status.Health != "OK" || all[0].Status.HealthRollup != "Warning" {
				t.Fatalf("unexpected chassis: %v", err)
			}
			items, err := all[0].Sensors()
			if scenario == "member_404" {
				var partial *schemas.CollectionError
				if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[page+"/exhaust"]) != http.StatusNotFound {
					t.Fatalf("unexpected sensor failures: %v", err)
				}
			} else if err != nil {
				t.Fatal(err)
			}
			var index int
			for _, want := range samples {
				if scenario == "member_404" && want.id == "exhaust" {
					continue
				}
				if index >= len(items) {
					t.Fatalf("missing sensor %s", want.id)
				}
				got := items[index]
				index++
				if got.ID != want.id || string(got.ReadingType) != want.kind || got.ReadingUnits != want.unit || string(got.Status.Health) != want.health {
					t.Fatalf("unexpected data for sensor %s", want.id)
				}
				if want.reading == "" || want.reading == "null" {
					if got.Reading != nil {
						t.Fatalf("%s: expected nil", want.id)
					}
				} else if got.Reading == nil || fmt.Sprint(*got.Reading) != want.reading {
					t.Fatalf("%s: unexpected reading", want.id)
				}
			}
			if index != len(items) {
				t.Fatalf("unexpected extra sensors: %d", len(items)-index)
			}
			slices.Sort(wantGETs)
			slices.Sort(f.calls)
			if !slices.Equal(f.calls, wantGETs) {
				t.Fatalf("GETs = %v, want %v", f.calls, wantGETs)
			}
		})
	}
}

func TestChassisSensorsEmptyOrUnadvertised(t *testing.T) {
	const page = "/redfish/v1/Chassis/rack-4/Sensors"
	for _, tc := range []struct {
		body  string
		calls []string
	}{
		{`{"Thermal":{"@odata.id":"/redfish/v1/Chassis/rack-4/Thermal"}}`, nil},
		{fmt.Sprintf(`{"Thermal":{"@odata.id":"/redfish/v1/Chassis/rack-4/Thermal"},"Sensors":{"@odata.id":%q}}`, page), []string{page}},
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{page: driveVolumeReply(200, `{"Members":[]}`)}}
		var chassis schemas.Chassis
		if err := json.Unmarshal([]byte(tc.body), &chassis); err != nil {
			t.Fatal(err)
		}
		chassis.SetClient(f)
		items, err := chassis.Sensors()
		if err != nil || items != nil || !slices.Equal(f.calls, tc.calls) {
			t.Fatalf("%s: sensors %v, error %v, calls %v", tc.body, items, err, f.calls)
		}
	}
}

func TestChassisDiscoveryRetainsEnvironment(t *testing.T) {
	const chassis = "/redfish/v1/Chassis"
	const missing = chassis + "/unavailable"
	const sensors = chassis + "/B/Sensors"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(200, `{"Chassis":{"@odata.id":"/redfish/v1/Chassis"}}`),
		chassis:                    driveVolumeReply(200, `{"Members":[{"@odata.id":"/redfish/v1/Chassis/unavailable"},{"@odata.id":"/redfish/v1/Chassis/B"}],"Members@odata.nextLink":"/redfish/v1/Chassis?$skip=2"}`),
		chassis + "?$skip=2":       driveVolumeReply(200, `{"Members":[{"@odata.id":"/redfish/v1/Chassis/A"}]}`),
		missing:                    driveVolumeReply(404, `{}`),
		chassis + "/B":             driveVolumeReply(200, `{"Id":"B","Status":{"Health":"OK"},"Sensors":{"@odata.id":"/redfish/v1/Chassis/B/Sensors"}}`),
		chassis + "/A":             driveVolumeReply(200, `{"Id":"A"}`),
		sensors:                    driveVolumeReply(200, `{"Members":[{"@odata.id":"/redfish/v1/Chassis/B/Sensors/inlet"}]}`),
		sensors + "/inlet":         driveVolumeReply(200, `{"Id":"inlet","ReadingType":"Temperature","Reading":23.5,"ReadingUnits":"Cel"}`),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	items, err := root.Chassis()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected a 404 at the unavailable chassis: %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" || items[0].Status.Health != "OK" {
		t.Fatalf("unexpected chassis inventory: %v", items)
	}
	readings, err := items[0].Sensors()
	if err != nil || len(readings) != 1 {
		t.Fatalf("unexpected sensor inventory: %v, %v", readings, err)
	}
	inlet := readings[0]
	if inlet.ID != "inlet" || inlet.ReadingType != "Temperature" || inlet.Reading == nil || *inlet.Reading != 23.5 || inlet.ReadingUnits != "Cel" {
		t.Fatalf("unexpected inlet reading: %v", inlet)
	}
}

func TestRootChassisCollectionAvailability(t *testing.T) {
	const collection = "/redfish/v1/Chassis"
	const advertised = `{"Chassis":{"@odata.id":"/redfish/v1/Chassis"}}`
	for _, tc := range []struct {
		name string
		root string
		code int
	}{
		{"absent", `{}`, 0},
		{"null", `{"Chassis":null}`, 0},
		{"empty", advertised, http.StatusOK},
		{"unavailable", advertised, http.StatusNotFound},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
				schemas.DefaultServiceRoot: driveVolumeReply(200, tc.root),
			}}
			wantGETs := []string{schemas.DefaultServiceRoot}
			if tc.code != 0 {
				f.routes[collection] = driveVolumeReply(tc.code, `{"Members":[]}`)
				wantGETs = append(wantGETs, collection)
			}
			root, err := gofish.ServiceRoot(f)
			if err != nil {
				t.Fatal(err)
			}
			items, err := root.Chassis()
			if tc.code == http.StatusNotFound {
				var partial *schemas.CollectionError
				if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[collection]) != http.StatusNotFound {
					t.Fatalf("expected a collection URI failure: %v", err)
				}
			} else if err != nil {
				t.Fatal(err)
			}
			if len(items) != 0 || !slices.Equal(f.calls, wantGETs) {
				t.Fatalf("unexpected items %v or GETs %v", items, f.calls)
			}
		})
	}
}
