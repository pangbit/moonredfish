package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFileSystemReadsOwnDeclaredClass(t *testing.T) {
	const fs = "/redfish/v1/StorageServices/site/FileSystems/B"
	const class = "/redfish/v1/StorageServices/site/Policies/assigned"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		fs: driveVolumeReply(http.StatusOK, `{
			"ClassOfService":{"@odata.id":"/redfish/v1/StorageServices/site/unrequested-root-decoy"},
			"Links":{"ClassOfService":{"@odata.id":"`+class+`"}}
		}`),
		class: driveVolumeReply(http.StatusOK, `{
			"@odata.id":"`+class+`","Id":"assigned","ClassOfServiceVersion":"00.07.02",
			"DataProtectionLinesOfService":[{"@odata.id":"`+class+`/unrequested-protection"}],
			"DataSecurityLinesOfService":[{"@odata.id":"`+class+`/unrequested-security"}]
		}`),
	}}
	owner, err := schemas.GetFileSystem(f, fs)
	if err != nil || owner == nil || !slices.Equal(f.calls, []string{fs}) {
		t.Fatalf("unexpected file system or immediate side request: %+v %v %v", owner, err, f.calls)
	}
	policy, err := owner.ClassOfService()
	if err != nil || policy == nil || policy.ODataID != class || policy.ClassOfServiceVersion != "00.07.02" ||
		!slices.Equal(f.calls, []string{fs, class}) {
		t.Fatalf("unexpected policy or detail fetch: %+v %v %v", policy, err, f.calls)
	}
}

func TestFileSystemDoesNotInferClassOfService(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/FileSystems/0"
	const unset = "/redfish/v1/StorageServices/site/FileSystems/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"ClassOfService":{"@odata.id":"/redfish/v1/StorageServices/site/unrequested-root-decoy"}}`),
		unset:   driveVolumeReply(http.StatusOK, `{"Links":{"ClassOfService":null}}`),
	}}
	for _, uri := range []string{missing, unset} {
		owner, err := schemas.GetFileSystem(f, uri)
		if err != nil || owner == nil {
			t.Fatalf("unexpected owner: %+v %v", owner, err)
		}
		policy, err := owner.ClassOfService()
		if err != nil || policy != nil {
			t.Fatalf("unexpected inferred policy: %+v %v", policy, err)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset}) {
		t.Fatalf("unexpected policy request: %v", f.calls)
	}
}

func TestFileSystemRetainsClassReadFailure(t *testing.T) {
	const fs = "/redfish/v1/StorageServices/site/FileSystems/B"
	const class = "/redfish/v1/StorageServices/site/Policies/unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		fs:    driveVolumeReply(http.StatusOK, `{"Links":{"ClassOfService":{"@odata.id":"`+class+`"}}}`),
		class: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic policy unavailable"}}`),
	}}
	owner, err := schemas.GetFileSystem(f, fs)
	if err != nil || owner == nil {
		t.Fatalf("unexpected owner: %+v %v", owner, err)
	}
	_, err = owner.ClassOfService()
	if status(err) != http.StatusNotFound || !slices.Equal(f.calls, []string{fs, class}) {
		t.Fatalf("unexpected class error or request: %v %v", err, f.calls)
	}
}
