package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReadsOnlyDeclaredClass(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/B"
	const classURI = "/redfish/v1/StorageServices/site/Policy/assigned"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"Links":{"ClassOfService":{"@odata.id":"`+classURI+`"},
			"ProvidingStoragePool":{"@odata.id":"`+uri+`/unrequested-pool"}}}`),
		classURI: driveVolumeReply(http.StatusOK, `{"@odata.id":"`+classURI+`","ClassOfServiceVersion":"00.08.03",
			"DataSecurityLinesOfService":[{"@odata.id":"`+classURI+`/unrequested-security"}]}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected volume or class request: %+v %v %v", volume, err, f.calls)
	}
	policy, err := volume.ClassOfService()
	if err != nil || policy == nil || policy.ODataID != classURI || policy.ClassOfServiceVersion != "00.08.03" ||
		!slices.Equal(f.calls, []string{uri, classURI}) {
		t.Fatalf("unexpected class or extra request: %+v %v %v", policy, err, f.calls)
	}
}

func TestVolumeDoesNotInferMissingClass(t *testing.T) {
	const absent = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const declared = "/redfish/v1/StorageServices/site/Volumes/2"
	const unavailable = "/redfish/v1/StorageServices/site/Policy/unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		absent: driveVolumeReply(http.StatusOK, `{"ClassOfService":{"@odata.id":"/redfish/v1/unrequested-root-decoy"},
			"Links":{"ProvidingStoragePool":{"@odata.id":"`+absent+`/unrequested-pool"}}}`),
		unset:       driveVolumeReply(http.StatusOK, `{"Links":{"ClassOfService":null}}`),
		declared:    driveVolumeReply(http.StatusOK, `{"Links":{"ClassOfService":{"@odata.id":"`+unavailable+`"}}}`),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic class unavailable"}}`),
	}}
	for _, uri := range []string{absent, unset} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil {
			t.Fatalf("unexpected source volume: %+v %v", volume, err)
		}
		policy, err := volume.ClassOfService()
		if err != nil || policy != nil {
			t.Fatalf("unexpected inferred class: %+v %v", policy, err)
		}
	}
	volume, err := schemas.GetVolume(f, declared)
	if err != nil || volume == nil {
		t.Fatalf("unexpected declaring volume: %+v %v", volume, err)
	}
	_, err = volume.ClassOfService()
	if status(err) != http.StatusNotFound || !slices.Equal(f.calls, []string{absent, unset, declared, unavailable}) {
		t.Fatalf("unexpected missing class outcome: %v %v", err, f.calls)
	}
}
