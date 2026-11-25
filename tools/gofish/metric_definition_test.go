package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestTelemetryMetricDefinitionMetadata(t *testing.T) {
	const service = "/redfish/v1/TelemetryService"
	const defs = service + "/MetricCatalog/current"
	const next = defs + "?$skiptoken=second"
	const calculated, unavailable, state = defs + "/temperature", defs + "/unavailable", defs + "/state"
	const source = "/redfish/v1/Chassis/{Rack}/Sensors/inlet#/Reading"
	stateBody := fmt.Sprintf(`{"Id":"state","MetricType":"Discrete","MetricDataType":"Enumeration","Implementation":"VendorMeter","Precision":null,"Units":null,"MetricProperties":[%q]}`, source)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"TelemetryService":{"@odata.id":%q}}`, service)),
		service:                    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"MetricDefinitions":{"@odata.id":%q}}`, defs)),
		defs:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, calculated, unavailable, next)),
		next:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, state)),
		calculated: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"temperature","MetricType":"Gauge","MetricDataType":"Decimal","Implementation":"Calculated","Units":"Cel","IsLinear":false,"Precision":0,
			"PhysicalContext":"Intake","SensingInterval":"PT0.5S",
			"CalculationAlgorithm":"Average","CalculationParameters":[{"SourceMetric":%q}]
		}`, source)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		state:       driveVolumeReply(http.StatusOK, stateBody, stateBody),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	telemetry, err := root.TelemetryService()
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, service}) {
		t.Fatalf("summary unexpectedly fetched metric definitions: %v", f.calls)
	}
	items, err := telemetry.MetricDefinitions()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "temperature" || items[1].ID != "state" {
		t.Fatalf("unexpected collection order or unavailable metric definition: %+v %v", items, err)
	}
	a, b := items[0], items[1]
	if a.MetricType != "Gauge" || a.MetricDataType != "Decimal" || a.Implementation != "Calculated" ||
		a.Units != "Cel" || a.IsLinear || a.Precision == nil || *a.Precision != 0 ||
		a.PhysicalContext != "Intake" || a.SensingInterval != "PT0.5S" ||
		b.MetricType != "Discrete" || b.MetricDataType != "Enumeration" || b.Implementation != "VendorMeter" ||
		b.Precision != nil || b.Units != "" {
		t.Fatalf("unexpected declared definition metadata: %+v %+v", a, b)
	}
	direct, err := schemas.GetMetricDefinition(f, state)
	if err != nil || direct == nil || direct.ID != "state" {
		t.Fatalf("unexpected direct definition: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{schemas.DefaultServiceRoot, service, defs, next, calculated, unavailable, state, state}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected reads including any property or operand: %v", f.calls)
	}
}
