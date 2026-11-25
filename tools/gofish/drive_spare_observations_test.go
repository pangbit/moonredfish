package main

import (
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
