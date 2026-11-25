package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsSeparateBlockAndStripSizes(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"RAIDType":"RAID5","BlockSizeBytes":4096,"MaxBlockSizeBytes":16384,
			"StripSizeBytes":65536,"OptimumIOSizeBytes":262144,"Links":{"Drives":[{"@odata.id":"`+uri+`/unrequested-drive"}]}}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || volume.BlockSizeBytes == nil || *volume.BlockSizeBytes != 4096 ||
		volume.MaxBlockSizeBytes == nil || *volume.MaxBlockSizeBytes != 16384 ||
		volume.StripSizeBytes == nil || *volume.StripSizeBytes != 65536 ||
		volume.OptimumIOSizeBytes == nil || *volume.OptimumIOSizeBytes != 262144 ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected geometry or drive request: %+v %v %v", volume, err, f.calls)
	}
}

func TestVolumeDoesNotInferGeometryFields(t *testing.T) {
	const mirror = "/redfish/v1/Systems/node/Storage/array/Volumes/0"
	const explicit = "/redfish/v1/Systems/node/Storage/array/Volumes/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		mirror:   driveVolumeReply(http.StatusOK, `{"RAIDType":"RAID1","OptimumIOSizeBytes":65536}`),
		explicit: driveVolumeReply(http.StatusOK, `{"BlockSizeBytes":null,"MaxBlockSizeBytes":0,"StripSizeBytes":null}`),
	}}
	a, err := schemas.GetVolume(f, mirror)
	if err != nil || a == nil || a.BlockSizeBytes != nil || a.MaxBlockSizeBytes != nil || a.StripSizeBytes != nil ||
		a.OptimumIOSizeBytes == nil || *a.OptimumIOSizeBytes != 65536 {
		t.Fatalf("unexpected derived RAID geometry: %+v %v", a, err)
	}
	b, err := schemas.GetVolume(f, explicit)
	if err != nil || b == nil || b.BlockSizeBytes != nil || b.MaxBlockSizeBytes == nil || *b.MaxBlockSizeBytes != 0 ||
		b.StripSizeBytes != nil || !slices.Equal(f.calls, []string{mirror, explicit}) {
		t.Fatalf("unexpected explicit zero or source request: %+v %v %v", b, err, f.calls)
	}
}
