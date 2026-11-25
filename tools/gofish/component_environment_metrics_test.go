package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

type environmentMetricsOwner interface {
	EnvironmentMetrics() (*schemas.EnvironmentMetrics, error)
}

func TestComponentEnvironmentMetrics(t *testing.T) {
	const sensor = "/redfish/v1/Chassis/rack/Sensors/temperature"
	for _, tc := range []struct {
		kind, uri   string
		temp, watts float64
	}{
		{"processor", "/redfish/v1/Systems/node/Processors/cpu0", 57.25, 123.25},
		{"memory", "/redfish/v1/Systems/node/Memory/dimm0", 46.5, 5.25},
		{"drive", "/redfish/v1/Chassis/rack/Drives/disk0", 33.625, 8.125},
		{"controller", "/redfish/v1/Systems/node/Storage/array/Controllers/0", 48, 11.5},
		{"adapter", "/redfish/v1/Chassis/rack/NetworkAdapters/0", 49.75, 8.5},
		{"port", "/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0", 43.25, 1.25},
		{"pcie", "/redfish/v1/Chassis/rack/PCIeDevices/card", 46.25, 14.5},
	} {
		t.Run(tc.kind, func(t *testing.T) {
			environment := tc.uri + "/Telemetry/environment"
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
				tc.uri: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"EnvironmentMetrics":{"@odata.id":%q},"Metrics":{"@odata.id":%q}}`, environment, tc.uri+"/Telemetry/unavailable")),
				environment: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
				  "TemperatureCelsius":{"Reading":%g,"DataSourceUri":%q},"PowerWatts":{"Reading":%g}
				}`, tc.temp, sensor, tc.watts)),
			}}
			var owner environmentMetricsOwner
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
			case "adapter":
				owner, err = schemas.GetNetworkAdapter(f, tc.uri)
			case "port":
				owner, err = schemas.GetPort(f, tc.uri)
			case "pcie":
				owner, err = schemas.GetPCIeDevice(f, tc.uri)
			}
			if err != nil {
				t.Fatal(err)
			}
			result, err := owner.EnvironmentMetrics()
			if err != nil || result == nil {
				t.Fatalf("expected explicitly advertised environment metrics: %v", err)
			}
			if result.TemperatureCelsius.Reading == nil || *result.TemperatureCelsius.Reading != tc.temp ||
				result.TemperatureCelsius.DataSourceURI != sensor ||
				result.PowerWatts.Reading == nil || *result.PowerWatts.Reading != tc.watts {
				t.Fatalf("unexpected component readings: %+v", result)
			}
			if !slices.Equal(f.calls, []string{tc.uri, environment}) {
				t.Fatalf("unexpected GETs: %v", f.calls)
			}
		})
	}
}
