package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFacilitySeparateEnvironmentAndAmbientMetrics(t *testing.T) {
	const site = "/redfish/v1/Facilities/catalog/B"
	const environment = site + "/Readings/facility"
	const ambient = site + "/Readings/outdoors"
	const sensor = site + "/Sensors/outdoor-temp"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		site: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"FacilityType":"Building","EnvironmentMetrics":{"@odata.id":%q},
			"AmbientMetrics":{"@odata.id":%q,"Id":"outdoors",
				"TemperatureCelsius":{"Reading":0,"DataSourceUri":%q},"HumidityPercent":{"Reading":null}}
		}`, environment, ambient, sensor)),
		environment: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"facility","TemperatureCelsius":{"Reading":25.75},"HumidityPercent":{"Reading":40.5}
		}`, environment)),
		ambient: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"outdoors","TemperatureCelsius":{"Reading":-1.25}
		}`, ambient)),
	}}
	owner, err := schemas.GetFacility(f, site)
	if err != nil || !slices.Equal(f.calls, []string{site}) {
		t.Fatalf("unexpected owner or implicit GET: %+v %v %v", owner, err, f.calls)
	}
	local, err := owner.EnvironmentMetrics()
	if err != nil || local == nil || local.ODataID != environment || local.TemperatureCelsius.Reading == nil ||
		*local.TemperatureCelsius.Reading != 25.75 || local.HumidityPercent.Reading == nil || *local.HumidityPercent.Reading != 40.5 ||
		!slices.Equal(f.calls, []string{site, environment}) {
		t.Fatalf("unexpected local metrics or extra reads: %+v %v %v", local, err, f.calls)
	}
	outside, err := owner.AmbientMetrics()
	if err != nil || outside == nil || outside.ODataID != ambient ||
		outside.TemperatureCelsius.Reading == nil || *outside.TemperatureCelsius.Reading != 0 ||
		outside.TemperatureCelsius.DataSourceURI != sensor || outside.HumidityPercent.Reading != nil ||
		!slices.Equal(f.calls, []string{site, environment}) {
		t.Fatalf("unexpected inline outdoor metrics or extra reads: %+v %v %v", outside, err, f.calls)
	}
	next, err := owner.AmbientMetrics()
	if err != nil || next == nil || next.TemperatureCelsius.Reading == nil ||
		*next.TemperatureCelsius.Reading != -1.25 || next.HumidityPercent.Reading != nil ||
		!slices.Equal(f.calls, []string{site, environment, ambient}) {
		t.Fatalf("unexpected later outdoor sample or extra reads: %+v %v %v", next, err, f.calls)
	}
}

func TestFacilityMetricsDoNotUseOtherScopeAsFallback(t *testing.T) {
	const a = "/redfish/v1/Facilities/catalog/A"
	const b = "/redfish/v1/Facilities/catalog/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		a: driveVolumeReply(http.StatusOK, `{"AmbientMetrics":{"@odata.id":"/redfish/v1/Facilities/catalog/A/other"}}`),
		b: driveVolumeReply(http.StatusOK, `{"AmbientMetrics":null,"EnvironmentMetrics":{"@odata.id":"/redfish/v1/Facilities/catalog/B/other"}}`),
	}}
	first, err := schemas.GetFacility(f, a)
	if err != nil {
		t.Fatal(err)
	}
	second, err := schemas.GetFacility(f, b)
	if err != nil {
		t.Fatal(err)
	}
	local, localErr := first.EnvironmentMetrics()
	ambient, ambientErr := second.AmbientMetrics()
	if local != nil || localErr != nil || ambient != nil || ambientErr != nil ||
		!slices.Equal(f.calls, []string{a, b}) {
		t.Fatalf("unexpected metrics fallback: %+v %v %+v %v %v", local, localErr, ambient, ambientErr, f.calls)
	}
}
