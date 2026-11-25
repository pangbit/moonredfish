package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFileSystemSeparateAllocationAndNamingMetadata(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/FileSystems/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"BlockSizeBytes":4096,"ClusterSizeBytes":65536,"MaxFileNameLengthBytes":255,
			"CasePreserved":true,"CaseSensitive":false,"ExportedShares":{"@odata.id":%q}
		}`, uri+"/unrequested-shares")),
	}}
	value, err := schemas.GetFileSystem(f, uri)
	if err != nil || value == nil || value.BlockSizeBytes == nil || *value.BlockSizeBytes != 4096 ||
		value.ClusterSizeBytes == nil || *value.ClusterSizeBytes != 65536 || value.MaxFileNameLengthBytes == nil ||
		*value.MaxFileNameLengthBytes != 255 || !value.CasePreserved || value.CaseSensitive ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected metadata observation or extra share request: %+v %v %v", value, err, f.calls)
	}
}

func TestFileSystemGeometryDoesNotDeriveValues(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/FileSystems/0"
	const explicit = "/redfish/v1/StorageServices/site/FileSystems/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"BlockSizeBytes":4096,"CasePreserved":true}`),
		explicit: driveVolumeReply(http.StatusOK, `{"ClusterSizeBytes":null,"MaxFileNameLengthBytes":0,
			"CasePreserved":null,"CaseSensitive":false}`),
	}}
	a, err := schemas.GetFileSystem(f, missing)
	if err != nil || a == nil || a.ClusterSizeBytes != nil || a.MaxFileNameLengthBytes != nil || !a.CasePreserved || a.CaseSensitive {
		t.Fatalf("unexpected derived geometry or naming relation: %+v %v", a, err)
	}
	b, err := schemas.GetFileSystem(f, explicit)
	if err != nil || b == nil || b.ClusterSizeBytes != nil || b.MaxFileNameLengthBytes == nil ||
		*b.MaxFileNameLengthBytes != 0 || b.CasePreserved || b.CaseSensitive ||
		!slices.Equal(f.calls, []string{missing, explicit}) {
		t.Fatalf("unexpected reported zero, null or request: %+v %v %v", b, err, f.calls)
	}
}
