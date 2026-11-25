package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsOperationObservations(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"Operations":[
			{"Operation":"Rebuild","OperationName":"Legacy name","PercentageComplete":0,
			 "AssociatedFeaturesRegistry":{"@odata.id":"`+uri+`/unrequested-detail"}},
			{"OperationName":"Old scrub","PercentageComplete":null},
			{"Operation":"VendorWork","PercentageComplete":101}]}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || len(volume.Operations) != 3 {
		t.Fatalf("unexpected operation observations: %+v %v", volume, err)
	}
	a, b, c := volume.Operations[0], volume.Operations[1], volume.Operations[2]
	if a.Operation != "Rebuild" || a.OperationName != "Legacy name" ||
		a.PercentageComplete == nil || *a.PercentageComplete != 0 ||
		b.Operation != "" || b.OperationName != "Old scrub" || b.PercentageComplete != nil ||
		c.Operation != "VendorWork" || c.OperationName != "" || c.PercentageComplete == nil ||
		*c.PercentageComplete != 101 || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected reported fields or extra request: %+v %+v %+v %v", a, b, c, f.calls)
	}
}

func TestVolumeDoesNotDeriveOperationFields(t *testing.T) {
	const missing = "/redfish/v1/Systems/node/Storage/array/Volumes/0"
	const unset = "/redfish/v1/Systems/node/Storage/array/Volumes/1"
	const empty = "/redfish/v1/Systems/node/Storage/array/Volumes/2"
	const one = "/redfish/v1/Systems/node/Storage/array/Volumes/3"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{}`),
		unset:   driveVolumeReply(http.StatusOK, `{"Operations":null}`),
		empty:   driveVolumeReply(http.StatusOK, `{"Operations":[]}`),
		one:     driveVolumeReply(http.StatusOK, `{"Operations":[{"Operation":null,"OperationName":""}]}`),
	}}
	for _, uri := range []string{missing, unset} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil || volume.Operations != nil {
			t.Fatalf("unexpected derived operations for %s: %+v %v", uri, volume, err)
		}
	}
	volume, err := schemas.GetVolume(f, empty)
	if err != nil || volume == nil || volume.Operations == nil || len(volume.Operations) != 0 {
		t.Fatalf("unexpected empty report: %+v %v", volume, err)
	}
	volume, err = schemas.GetVolume(f, one)
	if err != nil || volume == nil || len(volume.Operations) != 1 || volume.Operations[0].Operation != "" ||
		volume.Operations[0].OperationName != "" || volume.Operations[0].PercentageComplete != nil ||
		!slices.Equal(f.calls, []string{missing, unset, empty, one}) {
		t.Fatalf("unexpected inferred row or side request: %+v %v %v", volume, err, f.calls)
	}
}
