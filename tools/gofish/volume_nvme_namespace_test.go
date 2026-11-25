package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeReportsScopedNVMeNamespaceMetadata(t *testing.T) {
	const a = "/redfish/v1/StorageServices/site/Volumes/B"
	const b = "/redfish/v1/Systems/node/Storage/array/Volumes/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		a: driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"NamespaceId":"0x0000000A",
			"NamespaceType":"Block","Type":"KeyValue","NVMeVersion":"2.0c","IsShareable":false},
			"Links":{"Controllers":[{"@odata.id":"`+a+`/unrequested-controller"}]}}`),
		b: driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"NamespaceId":"0x0000000A",
			"NamespaceType":"ZNS","NVMeVersion":null,"IsShareable":true}}`),
	}}
	first, err := schemas.GetVolume(f, a)
	if err != nil || first == nil {
		t.Fatalf("unexpected first volume: %+v %v", first, err)
	}
	second, err := schemas.GetVolume(f, b)
	if err != nil || second == nil {
		t.Fatalf("unexpected second volume: %+v %v", second, err)
	}
	x, y := first.NVMeNamespaceProperties, second.NVMeNamespaceProperties
	if x.NamespaceID != "0x0000000A" || y.NamespaceID != x.NamespaceID ||
		x.NamespaceType != "Block" || y.NamespaceType != "ZNS" || x.Type != "KeyValue" || y.Type != "" ||
		x.NVMeVersion != "2.0c" || y.NVMeVersion != "" || x.IsShareable || !y.IsShareable ||
		!slices.Equal(f.calls, []string{a, b}) {
		t.Fatalf("unexpected scoped metadata or extra GET: %+v %+v %v", x, y, f.calls)
	}
}

func TestVolumeDoesNotInferNVMeNamespaceType(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Volumes/0"
	const unset = "/redfish/v1/StorageServices/site/Volumes/1"
	const legacy = "/redfish/v1/StorageServices/site/Volumes/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"NamespaceType":"Block"}`),
		unset:   driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":null}`),
		legacy:  driveVolumeReply(http.StatusOK, `{"NVMeNamespaceProperties":{"Type":"KeyValue","IsShareable":null}}`),
	}}
	for _, uri := range []string{missing, unset} {
		volume, err := schemas.GetVolume(f, uri)
		if err != nil || volume == nil || volume.NVMeNamespaceProperties.NamespaceType != "" ||
			volume.NVMeNamespaceProperties.IsShareable {
			t.Fatalf("unexpected inferred namespace metadata: %+v %v", volume, err)
		}
	}
	volume, err := schemas.GetVolume(f, legacy)
	if err != nil || volume == nil || volume.NVMeNamespaceProperties.Type != "KeyValue" ||
		volume.NVMeNamespaceProperties.NamespaceType != "" || volume.NVMeNamespaceProperties.IsShareable ||
		!slices.Equal(f.calls, []string{missing, unset, legacy}) {
		t.Fatalf("unexpected legacy observation: %+v %v %v", volume, err, f.calls)
	}
}
