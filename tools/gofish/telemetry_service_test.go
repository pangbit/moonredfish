package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceRootTelemetrySummary(t *testing.T) {
	const service = "/redfish/v1/TelemetryService"
	const reports, definitions = service + "/Archive/current", service + "/Policy/definitions"
	body := fmt.Sprintf(`{
		"Id":"telemetry","ServiceEnabled":false,"MinCollectionInterval":"PT5.25S","MaxReports":0,
		"Status":{"State":"Disabled","Health":"Warning","HealthRollup":"VendorNewState"},
		"MetricReports":{"@odata.id":%q},"MetricReportDefinitions":{"@odata.id":%q},
		"Triggers":{"@odata.id":"/redfish/v1/TelemetryService/ignored-triggers"},
		"Actions":{"#TelemetryService.ClearMetricReports":{"target":"/redfish/v1/Actions/ignored"}}
	}`, reports, definitions)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"TelemetryService":{"@odata.id":%q}}`, service)),
		service:                    driveVolumeReply(http.StatusOK, body, body),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	summary, err := root.TelemetryService()
	if err != nil || summary == nil || summary.ID != "telemetry" || summary.ServiceEnabled ||
		summary.MinCollectionInterval != "PT5.25S" || summary.MaxReports == nil || *summary.MaxReports != 0 ||
		summary.Status.State != "Disabled" || summary.Status.Health != "Warning" || summary.Status.HealthRollup != "VendorNewState" {
		t.Fatalf("unexpected reported telemetry summary: %+v %v", summary, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, service}) {
		t.Fatalf("summary unexpectedly read reports, triggers or actions: %v", f.calls)
	}
	direct, err := schemas.GetTelemetryService(f, service)
	if err != nil || direct == nil || direct.ID != summary.ID {
		t.Fatalf("unexpected direct service: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, service, service}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
