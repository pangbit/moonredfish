package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerCoolingComponentAssembly(t *testing.T) {
	for _, tc := range []struct {
		kind, uri, part string
	}{
		{"supply", "/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B", "DEMO-PSU-FRU"},
		{"battery", "/redfish/v1/Chassis/rack/PowerSubsystem/Batteries/B", "DEMO-BATTERY-FRU"},
		{"fan", "/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/B", "DEMO-FAN-FRU"},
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
			case "supply":
				owner, err = schemas.GetPowerSupplyUnit(f, tc.uri)
			case "battery":
				owner, err = schemas.GetBattery(f, tc.uri)
			case "fan":
				owner, err = schemas.GetFan(f, tc.uri)
			}
			if err != nil {
				t.Fatal(err)
			}
			result, err := owner.Assembly()
			if err != nil || result == nil || result.AssembliesCount != 1 || len(result.Assemblies) != 1 {
				t.Fatalf("expected independently declared catalog: %+v %v", result, err)
			}
			if result.Assemblies[0].PartNumber != tc.part || result.Assemblies[0].BinaryDataURI != source {
				t.Fatalf("unexpected part information: %+v", result.Assemblies)
			}
			if !slices.Equal(f.calls, []string{tc.uri, catalog}) {
				t.Fatalf("unexpected GETs: %v", f.calls)
			}
		})
	}
}
