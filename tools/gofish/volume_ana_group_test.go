package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReadsOwnANAGroupNumber(t *testing.T) {
	const a = "/redfish/v1/StorageServices/site/Volumes/B"
	const b = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		a: driveVolumeReply(http.StatusOK, `{"ALUA":{"ANAGroupId":7.25},
			"Links":{"Controllers":[{"@odata.id":"`+a+`/unrequested-controller"}]}}`),
		b: driveVolumeReply(http.StatusOK, `{"ALUA":{"ANAGroupId":0}}`),
	}}
	first, err := schemas.GetVolume(f, a)
	if err != nil || first == nil || first.ALUA.ANAGroupID == nil || *first.ALUA.ANAGroupID != 7.25 {
		t.Fatalf("unexpected first volume ANA group: %+v %v", first, err)
	}
	second, err := schemas.GetVolume(f, b)
	if err != nil || second == nil || second.ALUA.ANAGroupID == nil || *second.ALUA.ANAGroupID != 0 ||
		!slices.Equal(f.calls, []string{a, b}) {
		t.Fatalf("unexpected second volume or resource request: %+v %v %v", second, err, f.calls)
	}
}

func TestVolumeDoesNotInferANAGroupNumber(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const omitted = "/redfish/v1/StorageServices/site/Volumes/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"ANAGroupId":12}`),
		unset:   driveVolumeReply(http.StatusOK, `{"ALUA":{"ANAGroupId":null}}`),
		omitted: driveVolumeReply(http.StatusOK, `{"ALUA":{}}`),
	}}
	for _, uri := range []string{missing, unset, omitted} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil || volume.ALUA.ANAGroupID != nil {
			t.Fatalf("unexpected inferred group for %s: %+v %v", uri, volume, err)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset, omitted}) {
		t.Fatalf("unexpected requests: %v", f.calls)
	}
}
