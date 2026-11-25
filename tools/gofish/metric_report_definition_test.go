package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestTelemetryMetricReportDefinitionMetadata(t *testing.T) {
	const service = "/redfish/v1/TelemetryService"
	const defs = service + "/Policy/definitions"
	const next = defs + "?$skiptoken=second"
	const periodic, absent, onRequest = defs + "/d1", defs + "/unavailable", defs + "/request"
	const archived, generated = service + "/Archive/current/B", service + "/Archive/current/request"
	pBody := fmt.Sprintf(`{
		"Id":"d1","MetricReportDefinitionType":"Periodic","MetricReportDefinitionEnabled":false,
		"ReportUpdates":"AppendStopsWhenFull","ReportTimespan":"PT10M",
		"Schedule":{"RecurrenceInterval":"PT5.25S","MaxOccurrences":0},
		"MetricReport":{"@odata.id":%q},"Status":{"State":"Disabled","Health":"OK"},
		"MetricProperties":["/redfish/v1/Chassis/{Rack}/Sensors/outlet#/Reading"],
		"Links":{"Triggers":[{"@odata.id":"/redfish/v1/TelemetryService/Triggers/ignored"}]}
	}`, archived)
	oBody := fmt.Sprintf(`{"Id":"request","MetricReportDefinitionType":"OnRequest","MetricReportDefinitionEnabled":null,"Schedule":null,"MetricReport":{"@odata.id":%q}}`, generated)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"TelemetryService":{"@odata.id":%q}}`, service)),
		service:                    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"MetricReportDefinitions":{"@odata.id":%q}}`, defs)),
		defs:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, periodic, absent, next)),
		next:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, onRequest)),
		periodic:                   driveVolumeReply(http.StatusOK, pBody, pBody),
		absent:                     driveVolumeReply(http.StatusNotFound, `{}`),
		onRequest:                  driveVolumeReply(http.StatusOK, oBody, oBody),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	telemetry, err := root.TelemetryService()
	if err != nil {
		t.Fatal(err)
	}
	items, err := telemetry.MetricReportDefinitions()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "d1" || items[1].ID != "request" {
		t.Fatalf("unexpected listed definitions: %+v %v", items, err)
	}
	p, o := items[0], items[1]
	if p.MetricReportDefinitionType != "Periodic" || o.MetricReportDefinitionType != "OnRequest" ||
		p.MetricReportDefinitionEnabled || o.MetricReportDefinitionEnabled ||
		p.Schedule.RecurrenceInterval != "PT5.25S" || p.Schedule.MaxOccurrences == nil || *p.Schedule.MaxOccurrences != 0 ||
		p.ReportTimespan != "PT10M" || p.ReportUpdates != "AppendStopsWhenFull" || p.Status.State != "Disabled" {
		t.Fatalf("unexpected definition metadata: %+v %+v", p, o)
	}
	var report schemas.MetricReport
	if err := json.Unmarshal([]byte(fmt.Sprintf(`{"Id":"B","MetricReportDefinition":{"@odata.id":%q}}`, periodic)), &report); err != nil {
		t.Fatal(err)
	}
	report.SetClient(f)
	declared, err := report.MetricReportDefinition()
	if err != nil || declared == nil || declared.ID != "d1" {
		t.Fatalf("unexpected definition of saved report: %+v %v", declared, err)
	}
	direct, err := schemas.GetMetricReportDefinition(f, onRequest)
	if err != nil || direct == nil || direct.MetricReportDefinitionType != "OnRequest" {
		t.Fatalf("unexpected direct definition: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{schemas.DefaultServiceRoot, service, defs, next, periodic, absent, onRequest, periodic, onRequest}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs including any report/member generation endpoints: %v", f.calls)
	}
}
