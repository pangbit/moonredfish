package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveReportsSeparateEncryptionAbilityAndStatus(t *testing.T) {
	const a = "/redfish/v1/StorageServices/site/Drives/B"
	const b = "/redfish/v1/Chassis/rack/Drives/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		a: driveVolumeReply(http.StatusOK, `{"Id":"B","EncryptionAbility":"SelfEncryptingDrive","EncryptionStatus":"Unecrypted",
			"Links":{"Volumes":[{"@odata.id":"`+a+`/unrequested-volume"}]}}`),
		b: driveVolumeReply(http.StatusOK, `{"Id":"B","EncryptionAbility":"VendorAbility","EncryptionStatus":"Locked"}`),
	}}
	x, err := schemas.GetDrive(f, a)
	if err != nil || x == nil || x.EncryptionAbility != "SelfEncryptingDrive" || x.EncryptionStatus != "Unecrypted" {
		t.Fatalf("unexpected first drive: %+v %v", x, err)
	}
	y, err := schemas.GetDrive(f, b)
	if err != nil || y == nil || y.EncryptionAbility != "VendorAbility" || y.EncryptionStatus != "Locked" ||
		!slices.Equal(f.calls, []string{a, b}) {
		t.Fatalf("unexpected second drive or extra request: %+v %v %v", y, err, f.calls)
	}
}

func TestDriveDoesNotInferEncryptionStatus(t *testing.T) {
	const absent = "/redfish/v1/StorageServices/site/Drives/0"
	const unset = "/redfish/v1/StorageServices/site/Drives/1"
	const empty = "/redfish/v1/StorageServices/site/Drives/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		absent: driveVolumeReply(http.StatusOK, `{"EncryptionAbility":"SelfEncryptingDrive"}`),
		unset:  driveVolumeReply(http.StatusOK, `{"EncryptionAbility":null,"EncryptionStatus":null}`),
		empty:  driveVolumeReply(http.StatusOK, `{"EncryptionStatus":""}`),
	}}
	a, err := schemas.GetDrive(f, absent)
	if err != nil || a == nil || a.EncryptionAbility != "SelfEncryptingDrive" || a.EncryptionStatus != "" {
		t.Fatalf("unexpected inferred status: %+v %v", a, err)
	}
	for _, uri := range []string{unset, empty} {
		drive, err := schemas.GetDrive(f, uri)
		if err != nil || drive == nil || drive.EncryptionStatus != "" || drive.EncryptionAbility != "" {
			t.Fatalf("unexpected observation for %s: %+v %v", uri, drive, err)
		}
	}
	if !slices.Equal(f.calls, []string{absent, unset, empty}) {
		t.Fatalf("unexpected request: %v", f.calls)
	}
}
