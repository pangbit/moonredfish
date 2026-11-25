package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsCachePoliciesAndState(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"ReadCachePolicy":"AdaptiveReadAhead","WriteCachePolicy":"ProtectedWriteBack",
			"WriteCacheState":"Degraded","WriteHoleProtectionPolicy":"Journaling",
			"Links":{"JournalingMedia":{"@odata.id":"`+uri+`/unrequested-journal"}}}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || volume.ReadCachePolicy != "AdaptiveReadAhead" ||
		volume.WriteCachePolicy != "ProtectedWriteBack" || volume.WriteCacheState != "Degraded" ||
		volume.WriteHoleProtectionPolicy != "Journaling" || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected cache observation or extra media fetch: %+v %v %v", volume, err, f.calls)
	}
}

func TestVolumeDoesNotDefaultCacheObservations(t *testing.T) {
	const explicit = "/redfish/v1/Systems/node/Storage/array/Volumes/0"
	const off = "/redfish/v1/Systems/node/Storage/array/Volumes/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		explicit: driveVolumeReply(http.StatusOK, `{"ReadCachePolicy":"","WriteCachePolicy":"VendorPolicy","WriteCacheState":null}`),
		off:      driveVolumeReply(http.StatusOK, `{"WriteHoleProtectionPolicy":"Off"}`),
	}}
	a, err := schemas.GetVolume(f, explicit)
	if err != nil || a == nil || a.ReadCachePolicy != "" || a.WriteCachePolicy != "VendorPolicy" ||
		a.WriteCacheState != "" || a.WriteHoleProtectionPolicy != "" {
		t.Fatalf("unexpected decoded cache values: %+v %v", a, err)
	}
	b, err := schemas.GetVolume(f, off)
	if err != nil || b == nil || b.ReadCachePolicy != "" || b.WriteCachePolicy != "" || b.WriteCacheState != "" ||
		b.WriteHoleProtectionPolicy != "Off" || !slices.Equal(f.calls, []string{explicit, off}) {
		t.Fatalf("unexpected default or extra fetch: %+v %v %v", b, err, f.calls)
	}
}
