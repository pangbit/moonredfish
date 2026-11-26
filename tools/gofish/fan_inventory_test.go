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

func TestThermalSubsystemConnectorReports(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const thermal = rack + "/ThermalSubsystem"
	const connectors = thermal + "/CoolantConnectors/"
	f := savedComputeFixture(t, "power-cooling-locations")
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	subsystem, err := chassis.ThermalSubsystem()
	if err != nil || subsystem == nil {
		t.Fatalf("thermal subsystem: %v, %v", subsystem, err)
	}
	if chassis.Status.Health != schemas.OKHealth || subsystem.Status.State != schemas.EnabledState ||
		subsystem.Status.Health != schemas.WarningHealth || subsystem.Status.HealthRollup != schemas.CriticalHealth {
		t.Fatal("unexpected chassis or subsystem status")
	}
	if !subsystem.FansFullSpeedOverrideEnable {
		t.Fatal("expected the full-speed override setting reported by the saved subsystem")
	}
	groups := subsystem.CoolantConnectorRedundancy
	if len(groups) != 2 || groups[0].GroupName != "Supply" || groups[0].Status.Health != schemas.CriticalHealth ||
		groups[1].GroupName != "Reserve" || groups[1].Status.Health != "" ||
		len(subsystem.FanRedundancy) != 1 || subsystem.FanRedundancy[0].Status.Health != schemas.OKHealth {
		t.Fatal("unexpected connector or fan group reports")
	}
	// The Go model keeps member links private. Decode the retained declaration locally.
	var declared struct {
		CoolantConnectorRedundancy []struct{ RedundancyGroup schemas.Links }
	}
	if err := json.Unmarshal(subsystem.RawData, &declared); err != nil {
		t.Fatal(err)
	}
	if len(declared.CoolantConnectorRedundancy) != 2 ||
		!slices.Equal(declared.CoolantConnectorRedundancy[0].RedundancyGroup.ToStrings(), []string{connectors + "B", connectors + "A"}) ||
		declared.CoolantConnectorRedundancy[1].RedundancyGroup == nil || len(declared.CoolantConnectorRedundancy[1].RedundancyGroup) != 0 {
		t.Fatal("unexpected declared connector membership")
	}
	if !slices.Equal(f.calls, []string{rack, thermal}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestThermalSubsystemFanOverridePresence(t *testing.T) {
	for _, tc := range []struct {
		body string
		want bool
	}{
		{`{}`, false},
		{`{"FansFullSpeedOverrideEnable":null}`, false},
		{`{"FansFullSpeedOverrideEnable":false}`, false},
		{`{"FansFullSpeedOverrideEnable":true}`, true},
	} {
		var subsystem schemas.ThermalSubsystem
		if err := json.Unmarshal([]byte(tc.body), &subsystem); err != nil {
			t.Fatal(err)
		}
		if got := subsystem.FansFullSpeedOverrideEnable; got != tc.want {
			t.Errorf("%s: got %t, want %t", tc.body, got, tc.want)
		}
	}
}

func TestSavedFanProperties(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1"
	f := savedComputeFixture(t, "power-cooling-locations")
	fan, err := schemas.GetFan(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if fan.FanDiameterMm == nil || *fan.FanDiameterMm != 80 ||
		fan.PhysicalContext != schemas.SystemBoardPhysicalContext || !fan.Replaceable || fan.HotPluggable {
		t.Fatal("fan assembly properties differ from the selected synthetic fan")
	}
	var presence struct {
		HotPluggable *bool
	}
	if err := json.Unmarshal(fan.RawData, &presence); err != nil || presence.HotPluggable == nil || *presence.HotPluggable {
		t.Fatal("expected an explicitly reported false hot-plug flag")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedFanAssetIdentifiers(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1"
	f := savedComputeFixture(t, "power-cooling-locations")
	fan, err := schemas.GetFan(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if fan.Manufacturer != "Example Air Systems" || fan.Model != "Demo Twin Rotor" ||
		fan.PartNumber != "00061-P" || fan.SparePartNumber != "00061-S" || fan.SerialNumber != "000019-FAN-DEMO" {
		t.Fatal("asset identifiers differ from the selected synthetic fan")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedFanRotorAndPower(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/1"
	f := savedComputeFixture(t, "power-cooling-locations")
	fan, err := schemas.GetFan(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	secondary := fan.SecondarySpeedPercent
	if fan.RatedSpeedRPM == nil || *fan.RatedSpeedRPM != 6000 ||
		fan.RatedSecondarySpeedRPM == nil || *fan.RatedSecondarySpeedRPM != 4000 ||
		fan.SpeedPercent.Reading == nil || *fan.SpeedPercent.Reading != 50 ||
		secondary.Reading == nil || *secondary.Reading != 25.3125 ||
		secondary.SpeedRPM == nil || *secondary.SpeedRPM != 1012.5 ||
		fan.PowerWatts.Reading == nil || *fan.PowerWatts.Reading != 18.75 {
		t.Fatal("fan ratings, rotor observations or total power differ from the saved record")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestChassisFanInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const subsystem = rack + "/ThermalSubsystem"
	const fans = subsystem + "/Fans"
	const next = fans + "?$skip=2"
	const first, missing, last = fans + "/B", fans + "/unavailable", fans + "/A"
	const unlisted = fans + "/C"
	subsystemBody := fmt.Sprintf(`{
	  "Fans":{"@odata.id":%q},
	  "FanRedundancy":[
	    {"GroupName":"Exhaust","RedundancyType":"NPlusM","MinNeededInGroup":2,"Status":{"Health":"OK"},
	     "RedundancyGroup":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]},
	    {"GroupName":"Intake","RedundancyType":"NotRedundant","MinNeededInGroup":1,"Status":{"State":"Enabled"},
	     "RedundancyGroup":[{"@odata.id":%q}]}
	  ]}`, fans, last, missing, first, unlisted)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:      driveVolumeReply(200, fmt.Sprintf(`{"ThermalSubsystem":{"@odata.id":%q}}`, subsystem)),
		subsystem: driveVolumeReply(200, subsystemBody),
		fans:      driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:      driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first:     driveVolumeReply(200, `{"Id":"B","SpeedPercent":{"Reading":42.5},"Status":{"Health":"OK"}}`),
		missing:   driveVolumeReply(404, `{}`),
		last:      driveVolumeReply(200, `{"Id":"A","SpeedPercent":{"Reading":0},"Status":{"Health":"Warning"}}`),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	thermal, err := chassis.ThermalSubsystem()
	if err != nil || thermal == nil {
		t.Fatalf("thermal subsystem: %v, %v", thermal, err)
	}
	groups := thermal.FanRedundancy
	if len(groups) != 2 || groups[0].GroupName != "Exhaust" || groups[0].Status.Health != "OK" ||
		groups[1].GroupName != "Intake" || groups[1].Status.Health != "" {
		t.Fatalf("unexpected fan group metadata: %+v", groups)
	}
	// GoFish keeps member URIs private. Inspect the retained response with its link decoder.
	var declared struct {
		FanRedundancy []struct{ RedundancyGroup schemas.Links }
	}
	if err := json.Unmarshal(thermal.RawData, &declared); err != nil {
		t.Fatal(err)
	}
	if len(declared.FanRedundancy) != 2 ||
		!slices.Equal(declared.FanRedundancy[0].RedundancyGroup.ToStrings(), []string{last, missing, first}) ||
		!slices.Equal(declared.FanRedundancy[1].RedundancyGroup.ToStrings(), []string{unlisted}) {
		t.Fatal("unexpected declared fan membership")
	}
	items, err := thermal.Fans()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(items) != 2 {
		t.Fatalf("expected two readable fans, got %d", len(items))
	}
	for i, want := range []struct {
		id      string
		health  schemas.Health
		percent float64
	}{{"B", "OK", 42.5}, {"A", "Warning", 0}} {
		item := items[i]
		if item.ID != want.id || item.Status.Health != want.health {
			t.Fatalf("member %d: id=%q health=%q", i, item.ID, item.Status.Health)
		}
		// The subsystem returns ThermalFan. Decode the same response with the modern Fan schema for SpeedPercent.
		var modern schemas.Fan
		if err := json.Unmarshal(item.RawData, &modern); err != nil {
			t.Fatal(err)
		}
		if modern.SpeedPercent.Reading == nil || *modern.SpeedPercent.Reading != want.percent {
			t.Fatalf("fan %s: expected %v percent", want.id, want.percent)
		}
	}
}

func TestFanRedundancyPresence(t *testing.T) {
	for _, tc := range []struct {
		body    string
		wantNil bool
	}{
		{`{}`, true},
		{`{"FanRedundancy":null}`, true},
		{`{"FanRedundancy":[]}`, false},
	} {
		var thermal schemas.ThermalSubsystem
		if err := json.Unmarshal([]byte(tc.body), &thermal); err != nil {
			t.Fatal(err)
		}
		if len(thermal.FanRedundancy) != 0 || (thermal.FanRedundancy == nil) != tc.wantNil {
			t.Fatalf("%s: unexpected group slice", tc.body)
		}
	}
}
