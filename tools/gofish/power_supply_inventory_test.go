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

func TestReportedPowerSupplyInputs(t *testing.T) {
	const powerURI = "/redfish/v1/Chassis/rack/Power"
	const supplyURI = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
	f := savedComputeFixture(t, "power-cooling-locations")
	power, err := schemas.GetPower(f, powerURI)
	if err != nil {
		t.Fatal(err)
	}
	if len(power.PowerSupplies) != 2 {
		t.Fatalf("expected two embedded supplies, got %d", len(power.PowerSupplies))
	}
	a, b := power.PowerSupplies[0], power.PowerSupplies[1]
	if a.MemberID != "1" || a.PowerSupplyType != "AC" || a.LineInputVoltageType != "ACMidLine" ||
		a.LineInputVoltage == nil || *a.LineInputVoltage != 0 ||
		b.MemberID != "2" || b.PowerSupplyType != "" || b.LineInputVoltageType != "FutureLineClass" ||
		b.LineInputVoltage == nil || *b.LineInputVoltage != 231.5 {
		t.Fatal("unexpected embedded supply input")
	}
	supply, err := schemas.GetPowerSupplyUnit(f, supplyURI)
	if err != nil {
		t.Fatal(err)
	}
	if supply.PowerSupplyType != "ACorDC" || supply.InputNominalVoltageType != "AC200To240V" {
		t.Fatal("unexpected standalone supply input")
	}
	if !slices.Equal(f.calls, []string{powerURI, supplyURI}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestReportedPowerSupplyInputRanges(t *testing.T) {
	const powerURI = "/redfish/v1/Chassis/rack/Power"
	const supplyURI = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
	f := savedComputeFixture(t, "power-cooling-locations")
	power, err := schemas.GetPower(f, powerURI)
	if err != nil {
		t.Fatal(err)
	}
	if len(power.PowerSupplies) != 2 || len(power.PowerSupplies[1].InputRanges) != 2 ||
		power.PowerSupplies[0].InputRanges == nil || len(power.PowerSupplies[0].InputRanges) != 0 {
		t.Fatal("expected two ranges on member 2 and an empty list on member 1")
	}
	equals := func(p *float64, want float64) bool { return p != nil && *p == want }
	a, b := power.PowerSupplies[1].InputRanges[0], power.PowerSupplies[1].InputRanges[1]
	if a.InputType != "AC" || !equals(a.MinimumVoltage, 200.5) || !equals(a.MaximumVoltage, 240) ||
		!equals(a.MinimumFrequencyHz, 47.5) || !equals(a.MaximumFrequencyHz, 63) || !equals(a.OutputWattage, 1200.5) ||
		b.InputType != "DC" || !equals(b.MinimumVoltage, 48) || !equals(b.MaximumVoltage, 60) ||
		!equals(b.MinimumFrequencyHz, 0) || b.MaximumFrequencyHz != nil || b.OutputWattage != nil {
		t.Fatal("unexpected ordered embedded input ranges")
	}
	supply, err := schemas.GetPowerSupplyUnit(f, supplyURI)
	if err != nil {
		t.Fatal(err)
	}
	ranges := supply.InputRanges
	if len(ranges) != 2 || ranges[0].NominalVoltageType != "AC200To240V" || !equals(ranges[0].CapacityWatts, 950.5) ||
		ranges[1].NominalVoltageType != "AC100To127V" || !equals(ranges[1].CapacityWatts, 700) {
		t.Fatal("unexpected ordered standalone input ranges")
	}
	if !slices.Equal(f.calls, []string{powerURI, supplyURI}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestReportedLegacyPowerMeasurements(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Power"
	f := savedComputeFixture(t, "power-cooling-locations")
	power, err := schemas.GetPower(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if len(power.PowerSupplies) != 2 {
		t.Fatalf("got %d embedded supplies", len(power.PowerSupplies))
	}
	a, b := power.PowerSupplies[0], power.PowerSupplies[1]
	if a.PowerInputWatts == nil || *a.PowerInputWatts != 0 || a.PowerOutputWatts != nil ||
		a.EfficiencyPercent != nil || a.LastPowerOutputWatts == nil || *a.LastPowerOutputWatts != 16 {
		t.Fatal("unexpected sparse power measurements on member 1")
	}
	if b.PowerInputWatts == nil || *b.PowerInputWatts != 500.5 || b.PowerOutputWatts == nil || *b.PowerOutputWatts != 400.25 ||
		b.EfficiencyPercent == nil || *b.EfficiencyPercent != 92.5 || b.LastPowerOutputWatts == nil || *b.LastPowerOutputWatts != 375.75 ||
		b.PowerCapacityWatts == nil || *b.PowerCapacityWatts != 1400 {
		t.Fatal("unexpected measured power, efficiency, average output or rated capacity on member 2")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestReportedSupplyServiceFields(t *testing.T) {
	const powerURI = "/redfish/v1/Chassis/rack/Power"
	const suppliesURI = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies"
	f := savedComputeFixture(t, "power-cooling-locations")
	power, err := schemas.GetPower(f, powerURI)
	if err != nil {
		t.Fatal(err)
	}
	if len(power.PowerSupplies) != 2 {
		t.Fatalf("got %d embedded supplies", len(power.PowerSupplies))
	}
	a, b := power.PowerSupplies[0], power.PowerSupplies[1]
	if a.FirmwareVersion != "" || a.HotPluggable || b.FirmwareVersion != " 001.07-B " || b.HotPluggable {
		t.Fatal("unexpected embedded firmware or hot-plug capability")
	}
	if a.PartNumber != "00001" || a.SparePartNumber != "" || b.PartNumber != "00042-L" || b.SparePartNumber != "00093-R" {
		t.Fatal("unexpected embedded current or spare part number")
	}
	for _, want := range []struct {
		id, firmware, hardware, current, spare string
		hotPluggable                           bool
	}{{"2", "002.00+R3", "HW-03", "00042-A", " 00918-B ", true}, {"1", "", "HW-07", "", "", false}} {
		supply, err := schemas.GetPowerSupplyUnit(f, suppliesURI+"/"+want.id)
		if err != nil {
			t.Fatal(err)
		}
		if supply.PartNumber != want.current || supply.SparePartNumber != want.spare ||
			supply.FirmwareVersion != want.firmware || supply.Version != want.hardware || supply.HotPluggable != want.hotPluggable {
			t.Fatalf("unexpected standalone service fields on supply %s", want.id)
		}
	}
	if !slices.Equal(f.calls, []string{powerURI, suppliesURI + "/2", suppliesURI + "/1"}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestDeclaredSupplyEfficiencyRatings(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/2"
	f := savedComputeFixture(t, "power-cooling-locations")
	supply, err := schemas.GetPowerSupplyUnit(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	ratings := supply.EfficiencyRatings
	if len(ratings) != 5 {
		t.Fatalf("expected five declared positions, got %d", len(ratings))
	}
	equal := func(p *float64, want float64) bool { return p != nil && *p == want }
	if !equal(ratings[0].LoadPercent, 75.5) || !equal(ratings[0].EfficiencyPercent, 93.25) ||
		ratings[1].LoadPercent != nil || ratings[1].EfficiencyPercent != nil ||
		!equal(ratings[2].LoadPercent, 25) || !equal(ratings[2].EfficiencyPercent, 88.75) ||
		!equal(ratings[3].LoadPercent, 0) || ratings[3].EfficiencyPercent != nil ||
		ratings[4].LoadPercent != nil || !equal(ratings[4].EfficiencyPercent, 90.5) {
		t.Fatal("unexpected load and efficiency pairs in the declared ratings")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestStandaloneSupplyLineProperties(t *testing.T) {
	const base = "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/"
	f := savedComputeFixture(t, "power-cooling-locations")
	rectifier, err := schemas.GetPowerSupplyUnit(f, base+"rectifier")
	if err != nil {
		t.Fatal(err)
	}
	if rectifier.LineInputStatus != schemas.NormalLineStatus || rectifier.InputNominalVoltageType != "AC200To240V" ||
		rectifier.OutputNominalVoltageType != "DC48V" || len(rectifier.OutputRails) != 0 {
		t.Fatal("unexpected rectifier input condition or nominal category")
	}
	rails, err := schemas.GetPowerSupplyUnit(f, base+"2")
	if err != nil {
		t.Fatal(err)
	}
	if rails.LineInputStatus != "" || rails.OutputNominalVoltageType != "" || len(rails.OutputRails) != 3 {
		t.Fatal("unexpected line properties on the multi-rail supply")
	}
	var future schemas.PowerSupplyUnit
	if err := json.Unmarshal([]byte(`{"LineInputStatus":"FutureCondition","OutputNominalVoltageType":"FutureOutput"}`), &future); err != nil {
		t.Fatal(err)
	}
	if future.LineInputStatus != "FutureCondition" || future.OutputNominalVoltageType != "FutureOutput" {
		t.Fatal("unknown line property text changed")
	}
	if !slices.Equal(f.calls, []string{base + "rectifier", base + "2"}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestChassisPowerSupplyInventory(t *testing.T) {
	const chassis = "/redfish/v1/Chassis/rack"
	const subsystem = chassis + "/PowerSubsystem"
	const supplies = subsystem + "/PowerSupplies"
	const next = supplies + "?$skip=2"
	const first, missing, last = supplies + "/B", supplies + "/unavailable", supplies + "/A"
	const unlisted = supplies + "/C"
	subsystemBody := fmt.Sprintf(`{
	  "Id":"PowerSubsystem","PowerSupplies":{"@odata.id":%q},
	  "PowerSupplyRedundancy":[{
	    "GroupName":"Main","RedundancyType":"NPlusM","MinNeededInGroup":2,"Status":{"Health":"OK"},
	    "RedundancyGroup":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]
	  }]}`, supplies, last, missing, first, unlisted)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		chassis:   driveVolumeReply(200, fmt.Sprintf(`{"Id":"rack","PowerSubsystem":{"@odata.id":%q}}`, subsystem)),
		subsystem: driveVolumeReply(200, subsystemBody),
		supplies:  driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:      driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first:     driveVolumeReply(200, `{"Id":"B","PowerCapacityWatts":1600,"Status":{"State":"Enabled","Health":"OK"}}`),
		missing:   driveVolumeReply(404, `{}`),
		last:      driveVolumeReply(200, `{"Id":"A","PowerCapacityWatts":750.5,"Status":{"State":"Enabled","Health":"Warning"}}`),
	}}
	rack, err := schemas.GetChassis(f, chassis)
	if err != nil {
		t.Fatal(err)
	}
	power, err := rack.PowerSubsystem()
	if err != nil || power == nil {
		t.Fatalf("power subsystem: %v, %v", power, err)
	}
	groups := power.PowerSupplyRedundancy
	if len(groups) != 1 || groups[0].GroupName != "Main" || groups[0].Status.Health != "OK" {
		t.Fatalf("unexpected power supply group metadata: %+v", groups)
	}
	// Inspect the fixture body with the same link decoder used by RedundantGroup.
	var declared struct {
		PowerSupplyRedundancy []struct{ RedundancyGroup schemas.Links }
	}
	if err := json.Unmarshal([]byte(subsystemBody), &declared); err != nil {
		t.Fatal(err)
	}
	if len(declared.PowerSupplyRedundancy) != 1 ||
		!slices.Equal(declared.PowerSupplyRedundancy[0].RedundancyGroup.ToStrings(), []string{last, missing, first, unlisted}) {
		t.Fatal("unexpected declared power supply membership")
	}
	items, err := power.PowerSupplies()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(items) != 2 {
		t.Fatalf("expected 2 readable power supplies, got %d", len(items))
	}
	for i, want := range []struct {
		id     string
		watts  float32
		health schemas.Health
	}{{"B", 1600, "OK"}, {"A", 750.5, "Warning"}} {
		got := items[i]
		if got.ID != want.id || got.PowerCapacityWatts == nil || *got.PowerCapacityWatts != want.watts ||
			got.Status.State != "Enabled" || got.Status.Health != want.health {
			t.Fatalf("supply %d: id=%q capacity=%v status=%+v", i, got.ID, got.PowerCapacityWatts, got.Status)
		}
	}
}

func TestPowerSupplyRedundancyPresence(t *testing.T) {
	for _, tc := range []struct {
		body    string
		wantNil bool
	}{
		{`{}`, true},
		{`{"PowerSupplyRedundancy":null}`, true},
		{`{"PowerSupplyRedundancy":[]}`, false},
	} {
		var power schemas.PowerSubsystem
		if err := json.Unmarshal([]byte(tc.body), &power); err != nil {
			t.Fatal(err)
		}
		if len(power.PowerSupplyRedundancy) != 0 || (power.PowerSupplyRedundancy == nil) != tc.wantNil {
			t.Fatalf("%s: unexpected group slice", tc.body)
		}
	}
}

func TestReportedLegacySupplyCounts(t *testing.T) {
	var power schemas.Power
	raw := `{"PowerControl":[],"Redundancy@odata.count":42,"PowerSupplies":[
		{"RelatedItem":[{"@odata.id":"/redfish/v1/Chassis/rack"}],"RelatedItem@odata.count":9007199254740993,"Redundancy@odata.count":0},
		{"RelatedItem@odata.count":0,"Redundancy":[],"Redundancy@odata.count":9223372036854775807},
		{"RelatedItem":[],"Redundancy@odata.count":null}]}`
	if err := json.Unmarshal([]byte(raw), &power); err != nil {
		t.Fatal(err)
	}
	if len(power.PowerSupplies) != 3 {
		t.Fatal("expected three embedded supplies")
	}
	a, b, c := power.PowerSupplies[0], power.PowerSupplies[1], power.PowerSupplies[2]
	if int64(a.RelatedItemCount) != 9007199254740993 || a.RedundancyCount != 0 ||
		b.RelatedItemCount != 0 || int64(b.RedundancyCount) != 9223372036854775807 ||
		c.RelatedItemCount != 0 || c.RedundancyCount != 0 {
		t.Fatal("unexpected member count annotations")
	}
}
