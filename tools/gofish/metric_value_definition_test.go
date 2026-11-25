package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestExplicitLegacyMetricValueDefinition(t *testing.T) {
	const legacy = "/redfish/v1/TelemetryService/MetricCatalog/legacy/source"
	const missing = "/redfish/v1/TelemetryService/MetricCatalog/legacy/unavailable"
	const pointer = "/redfish/v1/Chassis/rack/Sensors/flow#/Reading"
	body := fmt.Sprintf(`{"MetricValues":[
		{"MetricId":"reported-id","MetricProperty":%q,"MetricDefinition":{"@odata.id":%q}},
		{"MetricId":"reported-id","MetricProperty":%q},
		{"MetricProperty":%q},{"MetricDefinition":null},{"MetricDefinition":{"@odata.id":%q}}
	]}`, pointer, legacy, pointer, pointer, missing)
	var report schemas.MetricReport
	if err := json.Unmarshal([]byte(body), &report); err != nil {
		t.Fatal(err)
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		legacy:  driveVolumeReply(http.StatusOK, `{"Id":"legacy-source","MetricType":"Gauge","MetricDataType":"Decimal","Units":"Cel"}`),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
	}}
	values := report.MetricValues
	if len(values) != 5 || values[0].MetricID != "reported-id" || values[0].MetricProperty != pointer {
		t.Fatalf("unexpected samples: %+v", values)
	}
	for _, sample := range values[1:4] {
		definition, err := sample.MetricDefinition(f)
		if err != nil || definition != nil {
			t.Fatalf("non-link sample unexpectedly resolved a definition: %+v %v", definition, err)
		}
	}
	if len(f.calls) != 0 {
		t.Fatalf("metadata was treated as a URI: %v", f.calls)
	}
	resolved, err := values[0].MetricDefinition(f)
	if err != nil || resolved == nil || resolved.ID != "legacy-source" || resolved.Units != "Cel" {
		t.Fatalf("unexpected linked definition: %+v %v", resolved, err)
	}
	_, err = values[4].MetricDefinition(f)
	if status(err) != http.StatusNotFound || !slices.Equal(f.calls, []string{legacy, missing}) {
		t.Fatalf("unexpected linked error or GETs: %v %v", err, f.calls)
	}
}
