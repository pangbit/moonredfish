package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageControllerReportsCacheSizesAndHealth(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array/Controllers/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"Status":{"Health":"OK"},"CacheSummary":{
			"TotalCacheSizeMiB":2048,"PersistentCacheSizeMiB":0,"Status":{"Health":"Warning","HealthRollup":null}},
			"Links":{"Drives":[{"@odata.id":"`+uri+`/unrequested-drive"}]}}`),
	}}
	controller, err := schemas.GetStorageController(f, uri)
	if err != nil || controller == nil || controller.Status.Health != "OK" {
		t.Fatalf("unexpected controller: %+v %v", controller, err)
	}
	cache := controller.CacheSummary
	if cache.TotalCacheSizeMiB == nil || *cache.TotalCacheSizeMiB != 2048 ||
		cache.PersistentCacheSizeMiB == nil || *cache.PersistentCacheSizeMiB != 0 ||
		cache.Status.Health != "Warning" || cache.Status.HealthRollup != "" ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected cache observations or side request: %+v %v", cache, f.calls)
	}
}

func TestStorageControllerCacheSummaryDoesNotDeriveFields(t *testing.T) {
	const missing = "/redfish/v1/Systems/node/Storage/array/Controllers/0"
	const unset = "/redfish/v1/Systems/node/Storage/array/Controllers/1"
	const supplied = "/redfish/v1/Systems/node/Storage/array/Controllers/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing:  driveVolumeReply(http.StatusOK, `{"TotalCacheSizeMiB":2048,"Status":{"Health":"OK"}}`),
		unset:    driveVolumeReply(http.StatusOK, `{"CacheSummary":null}`),
		supplied: driveVolumeReply(http.StatusOK, `{"CacheSummary":{"TotalCacheSizeMiB":null,"Status":null}}`),
	}}
	for _, uri := range []string{missing, unset, supplied} {
		controller, err := schemas.GetStorageController(f, uri)
		if err != nil || controller == nil || controller.CacheSummary.TotalCacheSizeMiB != nil ||
			controller.CacheSummary.PersistentCacheSizeMiB != nil || controller.CacheSummary.Status.Health != "" {
			t.Fatalf("unexpected inferred cache observations for %s: %+v %v", uri, controller, err)
		}
	}
	if !slices.Equal(f.calls, []string{missing, unset, supplied}) {
		t.Fatalf("unexpected request: %v", f.calls)
	}
}
