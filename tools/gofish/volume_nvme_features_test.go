package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsNVMeNamespaceFeatures(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"Capacity":{"IsThinProvisioned":false},
			"NVMeNamespaceProperties":{"SupportsIOPerformanceHints":true,"NamespaceFeatures":{
			"SupportsAtomicTransactionSize":true,"SupportsDeallocatedOrUnwrittenLBError":false,
			"SupportsIOPerformanceHints":null,"SupportsNGUIDReuse":false,"SupportsThinProvisioning":true}},
			"Links":{"Controllers":[{"@odata.id":"`+uri+`/unrequested-controller"}]}}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil {
		t.Fatalf("unexpected volume: %+v %v", volume, err)
	}
	props := volume.NVMeNamespaceProperties
	flags := props.NamespaceFeatures
	if !props.SupportsIOPerformanceHints || !flags.SupportsAtomicTransactionSize ||
		flags.SupportsDeallocatedOrUnwrittenLBError || flags.SupportsIOPerformanceHints ||
		flags.SupportsNGUIDReuse || !flags.SupportsThinProvisioning || volume.Capacity.IsThinProvisioned ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected features, state or request: %+v %v", flags, f.calls)
	}
}

func TestVolumeDoesNotInferNVMeNamespaceFeatures(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const empty = "/redfish/v1/StorageServices/site/Volumes/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"NamespaceFeatures":{"SupportsThinProvisioning":true},
			"NVMeNamespaceProperties":{"SupportsIOPerformanceHints":true}}`),
		unset: driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"NamespaceFeatures":null}}`),
		empty: driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"NamespaceFeatures":{}}}`),
	}}
	for _, uri := range []string{missing, unset, empty} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil {
			t.Fatalf("unexpected volume for %s: %+v %v", uri, volume, err)
		}
		flags := volume.NVMeNamespaceProperties.NamespaceFeatures
		if flags.SupportsThinProvisioning || flags.SupportsIOPerformanceHints {
			t.Fatalf("unexpected inferred namespace flags for %s: %+v", uri, flags)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset, empty}) {
		t.Fatalf("unexpected requests: %v", f.calls)
	}
}
