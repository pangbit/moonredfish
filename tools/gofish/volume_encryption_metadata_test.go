package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsEncryptionMetadataOnly(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"Encrypted":false,
			"EncryptionTypes":["NativeDriveEncryption","VendorType","NativeDriveEncryption"],
			"Links":{"ProvidingStoragePool":{"@odata.id":"`+uri+`/unrequested-pool"}}}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || volume.Encrypted ||
		!slices.Equal(volume.EncryptionTypes, []schemas.EncryptionTypes{"NativeDriveEncryption", "VendorType", "NativeDriveEncryption"}) ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected encryption observations or extra request: %+v %v %v", volume, err, f.calls)
	}
}

func TestVolumeDoesNotInferEncryptedState(t *testing.T) {
	const absent = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const empty = "/redfish/v1/StorageServices/site/Volumes/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		absent: driveVolumeReply(http.StatusOK, `{"EncryptionTypes":["ControllerAssisted"]}`),
		unset:  driveVolumeReply(http.StatusOK, `{"Encrypted":null,"EncryptionTypes":null}`),
		empty:  driveVolumeReply(http.StatusOK, `{"Encrypted":true,"EncryptionTypes":[]}`),
	}}
	a, err := schemas.GetVolume(f, absent)
	if err != nil || a == nil || a.Encrypted || !slices.Equal(a.EncryptionTypes, []schemas.EncryptionTypes{"ControllerAssisted"}) {
		t.Fatalf("unexpected inferred encryption state: %+v %v", a, err)
	}
	b, err := schemas.GetVolume(f, unset)
	if err != nil || b == nil || b.Encrypted || b.EncryptionTypes != nil {
		t.Fatalf("unexpected null observation: %+v %v", b, err)
	}
	c, err := schemas.GetVolume(f, empty)
	if err != nil || c == nil || !c.Encrypted || c.EncryptionTypes == nil || len(c.EncryptionTypes) != 0 ||
		!slices.Equal(f.calls, []string{absent, unset, empty}) {
		t.Fatalf("unexpected empty type list or extra request: %+v %v %v", c, err, f.calls)
	}
}
