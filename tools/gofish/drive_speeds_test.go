package main

import (
	"encoding/json"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveBusSpeeds(t *testing.T) {
	speed := func(value *float64) string {
		if value == nil {
			return "nil"
		}
		return strconv.FormatFloat(*value, 'g', -1, 64)
	}
	cases := []struct{ body, capable, negotiated string }{
		{`{"CapableSpeedGbs":22.5,"NegotiatedSpeedGbs":12}`, "22.5", "12"},
		{`{"NegotiatedSpeedGbs":1.5}`, "nil", "1.5"},
		{`{"CapableSpeedGbs":null,"NegotiatedSpeedGbs":0}`, "nil", "0"},
		{`{"CapableSpeedGbs":6}`, "6", "nil"},
		{`{"CapableSpeedGbs":0,"NegotiatedSpeedGbs":null}`, "0", "nil"},
		{`{"Protocol":"SAS"}`, "nil", "nil"},
	}
	for _, c := range cases {
		var drive schemas.Drive
		if err := json.Unmarshal([]byte(c.body), &drive); err != nil {
			t.Fatal(err)
		}
		capable := speed(drive.CapableSpeedGbs)
		negotiated := speed(drive.NegotiatedSpeedGbs)
		if capable != c.capable || negotiated != c.negotiated {
			t.Errorf("%s: got (%s, %s), want (%s, %s)", c.body, capable, negotiated, c.capable, c.negotiated)
		}
	}
	for _, body := range []string{
		`{"CapacityBytes":4096,"CapableSpeedGbs":"12","NegotiatedSpeedGbs":6}`,
		`{"CapableSpeedGbs":12,"NegotiatedSpeedGbs":false}`,
	} {
		var drive schemas.Drive
		if json.Unmarshal([]byte(body), &drive) == nil {
			t.Errorf("expected invalid drive speed in %s", body)
		}
	}
}

func TestSavedDrivePhysicalInventory(t *testing.T) {
	saved := readChassisDriveArchive(t)
	fractional, zero := 7200.5, 0.0
	for _, tc := range []struct {
		id         string
		drive, bay schemas.FormFactor
		rpm        *float64
	}{
		{"B", schemas.Drive25FormFactor, schemas.Drive35FormFactor, &fractional},
		{"A", "FutureModule", "", &zero},
		{"L", "", schemas.Drive35FormFactor, nil},
	} {
		var d schemas.Drive
		if err := json.Unmarshal(saved["/redfish/v1/Drives/"+tc.id], &d); err != nil {
			t.Fatal(err)
		}
		if d.DriveFormFactor != tc.drive || d.SlotFormFactor != tc.bay ||
			(d.RotationSpeedRPM == nil) != (tc.rpm == nil) ||
			(tc.rpm != nil && *d.RotationSpeedRPM != *tc.rpm) {
			t.Errorf("unexpected physical inventory for saved drive %s", tc.id)
		}
	}
}

func TestSavedDriveSlotProtocols(t *testing.T) {
	saved := readChassisDriveArchive(t)
	for _, tc := range []struct {
		body     json.RawMessage
		protocol schemas.Protocol
		slot     []schemas.Protocol
		multi    bool
	}{
		{saved["/redfish/v1/Drives/B"], "SAS", []schemas.Protocol{"SATA", "", "SAS", "SATA", "FutureFabric"}, false},
		{saved["/redfish/v1/Drives/A"], "NVMe", []schemas.Protocol{}, true},
		{saved["/redfish/v1/Drives/L"], "", nil, false},
		{json.RawMessage(`{"Protocol":"NVMe","Multipath":null}`), "NVMe", nil, false},
	} {
		var d schemas.Drive
		if err := json.Unmarshal(tc.body, &d); err != nil {
			t.Fatal(err)
		}
		if d.Protocol != tc.protocol || d.Multipath != tc.multi ||
			(d.SlotCapableProtocols == nil) != (tc.slot == nil) || !slices.Equal(d.SlotCapableProtocols, tc.slot) {
			t.Errorf("got protocol %q, slot %#v, multipath %t", d.Protocol, d.SlotCapableProtocols, d.Multipath)
		}
	}
}
