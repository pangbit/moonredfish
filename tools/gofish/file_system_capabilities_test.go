package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFileSystemReportsAccessAndEncodings(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/FileSystems/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"AccessCapabilities":["Read",null,"","VendorCapability","Read"],
			"CharacterCodeSet":["UTF_8","Unicode",null],
			"ExportedShares":{"@odata.id":%q}
		}`, uri+"/unrequested-shares")),
	}}
	value, err := schemas.GetFileSystem(f, uri)
	if err != nil || value == nil ||
		!slices.Equal(value.AccessCapabilities, []schemas.StorageAccessCapability{"Read", "", "", "VendorCapability", "Read"}) ||
		!slices.Equal(value.CharacterCodeSet, []schemas.CharacterCodeSet{"UTF_8", "Unicode", ""}) ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected capability names/encoding or extra share request: %+v %v %v", value, err, f.calls)
	}
}

func TestFileSystemAccessAndEncodingsPresence(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/FileSystems/0"
	const reported = "/redfish/v1/StorageServices/site/FileSystems/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing:  driveVolumeReply(http.StatusOK, `{}`),
		reported: driveVolumeReply(http.StatusOK, `{"AccessCapabilities":[],"CharacterCodeSet":null}`),
	}}
	a, err := schemas.GetFileSystem(f, missing)
	if err != nil || a == nil || a.AccessCapabilities != nil || a.CharacterCodeSet != nil {
		t.Fatalf("unexpected absent capability metadata: %+v %v", a, err)
	}
	b, err := schemas.GetFileSystem(f, reported)
	if err != nil || b == nil || b.AccessCapabilities == nil || len(b.AccessCapabilities) != 0 || b.CharacterCodeSet != nil ||
		!slices.Equal(f.calls, []string{missing, reported}) {
		t.Fatalf("unexpected reported capability presence or extra request: %+v %v %v", b, err, f.calls)
	}
}
