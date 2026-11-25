package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestNetworkPCIeComponentAssembly(t *testing.T) {
	for _, tc := range []struct {
		kind, uri, part string
	}{
		{"network", "/redfish/v1/Chassis/rack/NetworkAdapters/0", "DEMO-NIC"},
		{"pcie", "/redfish/v1/Chassis/rack/PCIeDevices/0", "DEMO-PCIE"},
	} {
		t.Run(tc.kind, func(t *testing.T) {
			catalog, source := tc.uri+"/Parts/catalog", tc.uri+"/Parts/image"
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
				tc.uri: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Assembly":{"@odata.id":%q}}`, catalog)),
				catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
				  "Assemblies":[{"MemberId":"0","PartNumber":%q,"BinaryDataURI":%q}],"Assemblies@odata.count":1
				}`, tc.part, source)),
			}}
			var owner componentAssemblyOwner
			var err error
			switch tc.kind {
			case "network":
				owner, err = schemas.GetNetworkAdapter(f, tc.uri)
			case "pcie":
				owner, err = schemas.GetPCIeDevice(f, tc.uri)
			}
			if err != nil {
				t.Fatal(err)
			}
			result, err := owner.Assembly()
			if err != nil || result == nil || result.AssembliesCount != 1 || len(result.Assemblies) != 1 {
				t.Fatalf("expected each owner's own catalog: %+v %v", result, err)
			}
			if result.Assemblies[0].PartNumber != tc.part || result.Assemblies[0].BinaryDataURI != source {
				t.Fatalf("unexpected selected part data: %+v", result.Assemblies)
			}
			if !slices.Equal(f.calls, []string{tc.uri, catalog}) {
				t.Fatalf("unexpected GETs: %v", f.calls)
			}
		})
	}
}
