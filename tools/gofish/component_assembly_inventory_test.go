package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

type componentAssemblyOwner interface {
	Assembly() (*schemas.Assembly, error)
}

func TestComputeStorageComponentAssembly(t *testing.T) {
	for _, tc := range []struct {
		kind, uri, model string
	}{
		{"processor", "/redfish/v1/Systems/node/Processors/cpu0", "Demo CPU package"},
		{"memory", "/redfish/v1/Systems/node/Memory/dimm0", "Demo DIMM board"},
		{"drive", "/redfish/v1/Chassis/rack/Drives/disk0", "Demo drive FRU"},
		{"controller", "/redfish/v1/Systems/node/Storage/array/Controllers/A", "Demo cache board"},
	} {
		t.Run(tc.kind, func(t *testing.T) {
			catalog, source := tc.uri+"/Parts/catalog", tc.uri+"/Parts/image"
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
				tc.uri: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Assembly":{"@odata.id":%q}}`, catalog)),
				catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
				  "Assemblies":[{"MemberId":"0","Model":%q,"BinaryDataURI":%q}],"Assemblies@odata.count":1
				}`, tc.model, source)),
			}}
			var owner componentAssemblyOwner
			var err error
			switch tc.kind {
			case "processor":
				owner, err = schemas.GetProcessor(f, tc.uri)
			case "memory":
				owner, err = schemas.GetMemory(f, tc.uri)
			case "drive":
				owner, err = schemas.GetDrive(f, tc.uri)
			case "controller":
				owner, err = schemas.GetStorageController(f, tc.uri)
			}
			if err != nil {
				t.Fatal(err)
			}
			result, err := owner.Assembly()
			if err != nil || result == nil || result.AssembliesCount != 1 || len(result.Assemblies) != 1 {
				t.Fatalf("expected independently advertised catalog: %+v %v", result, err)
			}
			if result.Assemblies[0].MemberID != "0" || result.Assemblies[0].Model != tc.model || result.Assemblies[0].BinaryDataURI != source {
				t.Fatalf("unexpected component part metadata: %+v", result.Assemblies)
			}
			if !slices.Equal(f.calls, []string{tc.uri, catalog}) {
				t.Fatalf("unexpected GETs: %v", f.calls)
			}
		})
	}
}
