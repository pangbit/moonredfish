package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReadsOnlyCurrentNVMeLBAFormat(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"BlockSizeBytes":1024,"NVMeNamespaceProperties":{"FormattedLBASize":"0x03",
			"LBAFormat":{"LBADataSizeBytes":4096,"LBAMetadataSizeBytes":0},
			"LBAFormats":[{"LBADataSizeBytes":512,"LBAMetadataSizeBytes":8}]},
			"Links":{"Controllers":[{"@odata.id":"`+uri+`/unrequested-controller"}]}}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil || volume.BlockSizeBytes == nil || *volume.BlockSizeBytes != 1024 {
		t.Fatalf("unexpected base volume: %+v %v", volume, err)
	}
	res := volume.NVMeNamespaceProperties.LBAFormat
	if res.LBADataSizeBytes == nil || *res.LBADataSizeBytes != 4096 ||
		res.LBAMetadataSizeBytes == nil || *res.LBAMetadataSizeBytes != 0 || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected format or extra request: %+v %v", res, f.calls)
	}
}

func TestVolumeDoesNotInferActiveNVMeLBAFormat(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const reported = "/redfish/v1/StorageServices/site/Volumes/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing:  driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"FormattedLBASize":"0x03","LBAFormats":[{"LBADataSizeBytes":512}]}}`),
		unset:    driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"LBAFormat":null}}`),
		reported: driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"LBAFormat":{"LBADataSizeBytes":null}}}`),
	}}
	for _, uri := range []string{missing, unset, reported} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil || volume.NVMeNamespaceProperties.LBAFormat.LBADataSizeBytes != nil ||
			volume.NVMeNamespaceProperties.LBAFormat.LBAMetadataSizeBytes != nil {
			t.Fatalf("unexpected inferred active format for %s: %+v %v", uri, volume, err)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset, reported}) {
		t.Fatalf("unexpected request: %v", f.calls)
	}
}
