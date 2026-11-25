package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsNVMeFormatOptionsSeparately(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"FormattedLBASize":"0x0003",
			"NumberLBAFormats":6,"LBAFormatsSupported":["LBAFormat3",null,"","LBAFormat0"],
			"LBAFormat":{"LBADataSizeBytes":4096,"LBAMetadataSizeBytes":0}},
			"Links":{"Controllers":[{"@odata.id":"`+uri+`/unrequested-controller"}]}}`),
	}}
	volume, err := schemas.GetVolume(f, uri)
	if err != nil || volume == nil {
		t.Fatalf("unexpected volume: %+v %v", volume, err)
	}
	got := volume.NVMeNamespaceProperties
	if got.FormattedLBASize != "0x0003" || got.NumberLBAFormats == nil || *got.NumberLBAFormats != 6 ||
		!slices.Equal(got.LBAFormatsSupported, []schemas.LBAFormatType{"LBAFormat3", "", "", "LBAFormat0"}) ||
		got.LBAFormat.LBADataSizeBytes == nil || *got.LBAFormat.LBADataSizeBytes != 4096 ||
		got.LBAFormat.LBAMetadataSizeBytes == nil || *got.LBAFormat.LBAMetadataSizeBytes != 0 ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected format report or resource request: %+v %v", got, f.calls)
	}
}

func TestVolumeNVMeFormatOptionsAreNotInferred(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const other = "/redfish/v1/StorageServices/site/Volumes/2"
	const empty = "/redfish/v1/StorageServices/site/Volumes/3"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{}`),
		unset:   driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":null}`),
		other: driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"LBAFormat":{"LBADataSizeBytes":4096},
			"LBAFormats":[{"LBADataSizeBytes":512}]}}`),
		empty: driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"FormattedLBASize":null,"NumberLBAFormats":0,
			"LBAFormatsSupported":[]}}`),
	}}
	for _, uri := range []string{missing, unset, other, empty} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil {
			t.Fatalf("unexpected volume for %s: %+v %v", uri, volume, err)
		}
		got := volume.NVMeNamespaceProperties
		if got.FormattedLBASize != "" ||
			(uri == empty && (got.NumberLBAFormats == nil || *got.NumberLBAFormats != 0 ||
				got.LBAFormatsSupported == nil || len(got.LBAFormatsSupported) != 0)) ||
			(uri != empty && (got.NumberLBAFormats != nil || got.LBAFormatsSupported != nil)) {
			t.Fatalf("unexpected inferred format report for %s: %+v", uri, got)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset, other, empty}) {
		t.Fatalf("unexpected requests: %v", f.calls)
	}
}
