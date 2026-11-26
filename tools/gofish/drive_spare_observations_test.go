package main

import (
	"encoding/json"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveSpareObservationsDoNotSupplyVolumeMembership(t *testing.T) {
	const driveURI = "/redfish/v1/Chassis/rack/Drives/B"
	const volumeURI = "/redfish/v1/Systems/node/Storage/array/Volumes/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		driveURI:  driveVolumeReply(http.StatusOK, `{"HotspareType":"Dedicated","StatusIndicator":"VendorStandby","Status":{"Health":"Warning"}}`),
		volumeURI: driveVolumeReply(http.StatusOK, `{"RAIDType":"RAID1"}`),
	}}
	drive, err := schemas.GetDrive(f, driveURI)
	if err != nil || drive == nil || drive.HotspareType != "Dedicated" || drive.StatusIndicator != "VendorStandby" ||
		drive.Status.Health != "Warning" {
		t.Fatalf("unexpected drive observations: %+v %v", drive, err)
	}
	volume, err := schemas.GetVolume(f, volumeURI)
	if err != nil || volume == nil {
		t.Fatalf("unexpected volume: %+v %v", volume, err)
	}
	spares, err := volume.DedicatedSpareDrives()
	if err != nil || len(spares) != 0 || !slices.Equal(f.calls, []string{driveURI, volumeURI}) {
		t.Fatalf("unexpected inferred relationship or side request: %+v %v %v", spares, err, f.calls)
	}
}

func TestDriveDoesNotInferStatusIndicator(t *testing.T) {
	const missing = "/redfish/v1/Chassis/rack/Drives/0"
	const unset = "/redfish/v1/Chassis/rack/Drives/1"
	const empty = "/redfish/v1/Chassis/rack/Drives/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"HotspareType":"Global","Status":{"Health":"OK"}}`),
		unset:   driveVolumeReply(http.StatusOK, `{"HotspareType":null,"StatusIndicator":null}`),
		empty:   driveVolumeReply(http.StatusOK, `{"StatusIndicator":""}`),
	}}
	drive, err := schemas.GetDrive(f, missing)
	if err != nil || drive == nil || drive.HotspareType != "Global" || drive.StatusIndicator != "" {
		t.Fatalf("unexpected inferred indicator: %+v %v", drive, err)
	}
	for _, uri := range []string{unset, empty} {
		drive, err := schemas.GetDrive(f, uri)
		if err != nil || drive == nil || drive.HotspareType != "" || drive.StatusIndicator != "" {
			t.Fatalf("unexpected control case %s: %+v %v", uri, drive, err)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset, empty}) {
		t.Fatalf("unexpected requests: %v", f.calls)
	}
}

func TestSavedDriveLocatorAndReadiness(t *testing.T) {
	saved := readChassisDriveArchive(t)
	on, off := true, false
	for _, tc := range []struct {
		body   json.RawMessage
		active *bool
		led    schemas.IndicatorLED
		ready  bool
	}{
		{saved["/redfish/v1/Drives/B"], &off, "Blinking", true},
		{saved["/redfish/v1/Drives/A"], &on, "", false},
		{saved["/redfish/v1/Drives/L"], nil, "FutureMode", false},
		{json.RawMessage(`{"StatusIndicator":"OK","ReadyToRemove":true}`), nil, "", true},
		{json.RawMessage(`{"LocationIndicatorActive":null,"IndicatorLED":null,"ReadyToRemove":null}`), nil, "", false},
	} {
		var d schemas.Drive
		if err := json.Unmarshal(tc.body, &d); err != nil {
			t.Fatal(err)
		}
		if (d.LocationIndicatorActive == nil) != (tc.active == nil) ||
			(tc.active != nil && *d.LocationIndicatorActive != *tc.active) ||
			d.IndicatorLED != tc.led || d.ReadyToRemove != tc.ready {
			t.Errorf("unexpected locator or readiness values for %s", tc.body)
		}
	}
}

func TestSavedDriveCacheAndSparePolicy(t *testing.T) {
	saved := readChassisDriveArchive(t)
	for _, tc := range []struct {
		body  json.RawMessage
		cache bool
		mode  schemas.HotspareReplacementModeType
	}{
		{saved["/redfish/v1/Drives/B"], false, schemas.RevertibleHotspareReplacementModeType},
		{saved["/redfish/v1/Drives/A"], true, "FuturePolicy"},
		{saved["/redfish/v1/Drives/L"], false, ""},
		{json.RawMessage(`{"HotspareReplacementMode":"NonRevertible"}`), false, schemas.NonRevertibleHotspareReplacementModeType},
		{json.RawMessage(`{"WriteCacheEnabled":null,"HotspareType":"Dedicated"}`), false, ""},
	} {
		var d schemas.Drive
		if err := json.Unmarshal(tc.body, &d); err != nil {
			t.Fatal(err)
		}
		if d.WriteCacheEnabled != tc.cache || d.HotspareReplacementMode != tc.mode {
			t.Errorf("got write cache %t and replacement mode %q", d.WriteCacheEnabled, d.HotspareReplacementMode)
		}
	}
}
