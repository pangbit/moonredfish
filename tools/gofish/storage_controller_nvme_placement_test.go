package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageControllerReportsNVMePlacementCapabilities(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":{"MaxAttachedNamespaces":0,
			"NVMeControllerAttributes":{"ReportsNamespaceGranularity":true,"SupportsNVMSets":false,
			"SupportsEnduranceGroups":null}},"Links":{"Volumes":[{"@odata.id":"`+uri+`/unrequested-volume"}]}}`),
	}}
	controller, err := schemas.GetStorageController(f, uri)
	if err != nil || controller == nil {
		t.Fatalf("unexpected controller: %+v %v", controller, err)
	}
	info := controller.NVMeControllerProperties
	flags := info.NVMeControllerAttributes
	if info.MaxAttachedNamespaces == nil || *info.MaxAttachedNamespaces != 0 || !flags.ReportsNamespaceGranularity ||
		flags.SupportsNVMSets || flags.SupportsEnduranceGroups || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected namespace limit, flags or extra request: %+v %v", info, f.calls)
	}
}

func TestStorageControllerNVMePlacementDoesNotInferTopology(t *testing.T) {
	const missing = "/redfish/v1/Systems/node/Storage/array/Controllers/0"
	const unset = "/redfish/v1/Systems/node/Storage/array/Controllers/1"
	const limit = "/redfish/v1/Systems/node/Storage/array/Controllers/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"MaxAttachedNamespaces":99,"NVMeControllerAttributes":{"SupportsNVMSets":true}}`),
		unset:   driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":null}`),
		limit:   driveVolumeReply(http.StatusOK, `{"NVMeControllerProperties":{"MaxAttachedNamespaces":64}}`),
	}}
	for _, uri := range []string{missing, unset, limit} {
		controller, err := schemas.GetStorageController(f, uri)
		if err != nil || controller == nil {
			t.Fatalf("unexpected controller for %s: %+v %v", uri, controller, err)
		}
		info := controller.NVMeControllerProperties
		flags := info.NVMeControllerAttributes
		if (uri == limit && (info.MaxAttachedNamespaces == nil || *info.MaxAttachedNamespaces != 64)) ||
			(uri != limit && info.MaxAttachedNamespaces != nil) || flags.ReportsNamespaceGranularity ||
			flags.SupportsNVMSets || flags.SupportsEnduranceGroups {
			t.Fatalf("unexpected inferred capabilities for %s: %+v", uri, info)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset, limit}) {
		t.Fatalf("unexpected requests: %v", f.calls)
	}
}
