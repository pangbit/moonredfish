package main

import (
	"encoding/json"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/oem/smc"
	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedChassisAndAdapterLocations(t *testing.T) {
	// Each pair is an independent observation of the same enclosure and its adapter.
	const rack = `{"Location":{"PartLocation":{"ServiceLabel":"RACK-4"},"PartLocationContext":"Room 4"}}`
	const card = `{"Location":{"PartLocation":{"ServiceLabel":" NIC A "},"PartLocationContext":"Rear riser"},"Controllers":[{"Location":{"PartLocation":{"ServiceLabel":"Controller 1"},"PartLocationContext":"Adapter board"}}]}`
	const controllerOnly = `{"Controllers":[{"Location":{"PartLocation":{"ServiceLabel":"Controller 1"},"PartLocationContext":"Adapter board"}}]}`
	for _, tc := range []struct {
		name, chassis, adapter, chassisLabel, chassisContext, adapterLabel, adapterContext string
	}{
		{"both", rack, card, "RACK-4", "Room 4", " NIC A ", "Rear riser"},
		{"chassis_only", rack, controllerOnly, "RACK-4", "Room 4", "", ""},
		{"adapter_only", "{}", card, "", "", " NIC A ", "Rear riser"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var c schemas.Chassis
			var a schemas.NetworkAdapter
			if err := json.Unmarshal([]byte(tc.chassis), &c); err != nil {
				t.Fatal(err)
			}
			if err := json.Unmarshal([]byte(tc.adapter), &a); err != nil {
				t.Fatal(err)
			}
			if c.Location.PartLocation.ServiceLabel != tc.chassisLabel || c.Location.PartLocationContext != tc.chassisContext {
				t.Fatalf("unexpected chassis location: %+v", c.Location)
			}
			if a.Location.PartLocation.ServiceLabel != tc.adapterLabel || a.Location.PartLocationContext != tc.adapterContext {
				t.Fatalf("unexpected adapter location: %+v", a.Location)
			}
			if len(a.Controllers) != 1 || a.Controllers[0].Location.PartLocation.ServiceLabel != "Controller 1" || a.Controllers[0].Location.PartLocationContext != "Adapter board" {
				t.Fatal("expected the controller's independent location")
			}
		})
	}
}

func TestSavedChassisDimensions(t *testing.T) {
	const uri = "/redfish/v1/Chassis/sled-demo"
	f := savedComputeFixture(t, "power-cooling-locations")
	chassis, err := schemas.GetChassis(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if chassis.HeightMm == nil || *chassis.HeightMm != 65.75 ||
		chassis.WidthMm == nil || *chassis.WidthMm != 438.25 ||
		chassis.DepthMm == nil || *chassis.DepthMm != 610.5 ||
		chassis.WeightKg == nil || *chassis.WeightKg != 17.125 ||
		chassis.HeightRackUnits == nil || *chassis.HeightRackUnits != 1.5 {
		t.Fatal("mechanical dimensions differ from the selected chassis")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedRackMountSpace(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack"
	f := savedComputeFixture(t, "power-cooling-locations")
	rack, err := schemas.GetChassis(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if rack.ChassisType != "Rack" ||
		rack.RackMountCapacityUnits == nil || *rack.RackMountCapacityUnits != 42.5 ||
		rack.RackMountDepthMm == nil || *rack.RackMountDepthMm != 884.5 ||
		rack.RackMountWidth != schemas.EIA310TelcoRackMountWidth || rack.RackUnits != schemas.EIA310RackUnits ||
		rack.DepthMm == nil || *rack.DepthMm != 1100 || rack.HeightRackUnits != nil {
		t.Fatal("mounting space or external dimensions differ from the saved rack")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedChassisPartIdentifiers(t *testing.T) {
	const uri = "/redfish/v1/Chassis/sled-demo"
	f := savedComputeFixture(t, "power-cooling-locations")
	chassis, err := schemas.GetChassis(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if chassis.SKU != "0007-SKU" || chassis.PartNumber != "0014-PN" ||
		chassis.SparePartNumber != "0009-SP" || chassis.Version != "003-Rev.B" {
		t.Fatal("part identifiers or hardware revision differ from the saved chassis")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedChassisReplacementFlags(t *testing.T) {
	const uri = "/redfish/v1/Chassis/sled-demo"
	f := savedComputeFixture(t, "power-cooling-locations")
	chassis, err := schemas.GetChassis(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if !chassis.Replaceable || !chassis.HotPluggable || chassis.ReadyToRemove {
		t.Fatal("replacement flags or captured readiness differ from the saved chassis")
	}
	var saved struct{ ReadyToRemove *bool }
	if err := json.Unmarshal(chassis.RawData, &saved); err != nil || saved.ReadyToRemove == nil || *saved.ReadyToRemove {
		t.Fatal("fixture must explicitly report false for ReadyToRemove")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}

func TestSavedSupermicroChassisIdentifiers(t *testing.T) {
	for _, tc := range []struct {
		name, body, id, serial, guid string
	}{
		{"reported", `{"Oem":{"Supermicro":{"BoardID":"0x00bA","BoardSerialNumber":"0007-DEMO","GUID":"00000000-0000-4000-8000-00000000aBcD"}}}`, "0x00bA", "0007-DEMO", "00000000-0000-4000-8000-00000000aBcD"},
		{"wrong owner", `{"SerialNumber":"DEMO-enclosure","UUID":"standard-uuid","BoardID":"top-level","Oem":{"Other":{"GUID":"other","BoardSerialNumber":"other-serial"}}}`, "", "", ""},
		{"partial", `{"SerialNumber":"DEMO-enclosure","Oem":{"Supermicro":{"BoardID":"","GUID":null}}}`, "", "", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var chassis schemas.Chassis
			if err := json.Unmarshal([]byte(tc.body), &chassis); err != nil {
				t.Fatal(err)
			}
			result, err := smc.FromChassis(&chassis)
			if err != nil {
				t.Fatal(err)
			}
			if result.BoardID != tc.id || result.BoardSerialNumber != tc.serial || result.GUID != tc.guid {
				t.Fatal("Supermicro identifiers differ from the saved record")
			}
		})
	}
}

func TestSavedChassisEquipmentNames(t *testing.T) {
	const uri = "/redfish/v1/Chassis/sled-demo"
	f := savedComputeFixture(t, "power-cooling-locations")
	c, err := schemas.GetChassis(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(c.ElectricalSourceNames, []string{"Feed B", "", "", "Feed B", "Feed A"}) ||
		!slices.Equal(c.HeatingCoolingEquipmentNames, []string{"CDU 02", " Room A ", "CDU 02", "", ""}) {
		t.Fatal("equipment name order or text differs from the saved chassis")
	}
	if !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
	for _, tc := range []struct {
		body                    string
		powerEmpty, coolerEmpty bool
	}{
		{`{}`, false, false},
		{`{"ElectricalSourceNames":null,"HeatingCoolingEquipmentNames":[]}`, false, true},
		{`{"ElectricalSourceNames":[],"HeatingCoolingEquipmentNames":null}`, true, false},
	} {
		var fresh schemas.Chassis
		if err := json.Unmarshal([]byte(tc.body), &fresh); err != nil {
			t.Fatal(err)
		}
		if (fresh.ElectricalSourceNames != nil) != tc.powerEmpty || (fresh.HeatingCoolingEquipmentNames != nil) != tc.coolerEmpty {
			t.Fatal("unexpected nil or empty slice")
		}
	}
}

func TestSavedLocatorIndicators(t *testing.T) {
	on, off := true, false
	for _, tc := range []struct {
		body   string
		modern *bool
		legacy schemas.IndicatorLED
	}{
		{`{"LocationIndicatorActive":false,"IndicatorLED":"Blinking"}`, &off, "Blinking"},
		{`{"LocationIndicatorActive":true}`, &on, ""},
		{`{"IndicatorLED":"FutureMode"}`, nil, "FutureMode"},
		{`{"LocationIndicatorActive":null,"IndicatorLED":null}`, nil, ""},
	} {
		var c schemas.Chassis
		if err := json.Unmarshal([]byte(tc.body), &c); err != nil {
			t.Fatal(err)
		}
		if c.IndicatorLED != tc.legacy || (c.LocationIndicatorActive == nil) != (tc.modern == nil) ||
			(tc.modern != nil && *c.LocationIndicatorActive != *tc.modern) {
			t.Fatal("unexpected saved chassis indicators")
		}
		var fan schemas.Fan
		if err := json.Unmarshal([]byte(tc.body), &fan); err != nil {
			t.Fatal(err)
		}
		if fan.LocationIndicatorActive != (tc.modern != nil && *tc.modern) {
			t.Fatal("unexpected saved fan locator state")
		}
	}
}
