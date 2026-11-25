package main

import (
	"encoding/json"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestInlineTelemetryMetricReportValues(t *testing.T) {
	// A report GET can generate data for an OnRequest definition. Compare
	// decoding the same saved payload, not navigation to a report member.
	const pointer = "/redfish/v1/Chassis/rack/Sensors/flow#/Reading"
	body := []byte(`{
	  "Id":"B","Timestamp":"2026-01-06T10:00:00Z",
	  "MetricReportDefinition":{"@odata.id":"/redfish/v1/TelemetryService/Policy/definitions/d1"},
	  "MetricValues":[
	    {"MetricId":"counter","MetricProperty":"/redfish/v1/Chassis/rack/Sensors/flow#/Reading","MetricValue":"9007199254740993","Timestamp":"2026-01-06T09:02:00Z"},
	    {"MetricId":"counter","MetricProperty":"/redfish/v1/Chassis/rack/Sensors/flow#/Reading","MetricValue":"9007199254740992","Timestamp":"2026-01-06T09:00:00Z"},
	    {"MetricId":"null-text","MetricValue":"null","Timestamp":"2026-01-06T09:01:00Z"},
	    {"MetricId":"json-null","MetricValue":null,"Timestamp":null},{"MetricId":"not-reported"},
	    {"MetricId":"array","MetricValue":"[0,null]"},{"MetricId":"enabled","MetricValue":"false"}
	  ]
	}`)
	var report schemas.MetricReport
	if err := json.Unmarshal(body, &report); err != nil {
		t.Fatal(err)
	}
	if report.ID != "B" || report.Timestamp != "2026-01-06T10:00:00Z" {
		t.Fatalf("unexpected report identity or timestamp: %+v", report)
	}
	samples := report.MetricValues
	if len(samples) != 7 || samples[0].MetricID != "counter" || samples[1].MetricID != samples[0].MetricID ||
		samples[0].MetricProperty != pointer || samples[1].MetricProperty != pointer ||
		samples[0].MetricValue != "9007199254740993" || samples[1].MetricValue != "9007199254740992" ||
		samples[0].Timestamp != "2026-01-06T09:02:00Z" || samples[1].Timestamp != "2026-01-06T09:00:00Z" ||
		samples[2].MetricValue != "null" || samples[3].MetricValue != "" || samples[4].MetricValue != "" ||
		samples[5].MetricValue != "[0,null]" || samples[6].MetricValue != "false" {
		t.Fatalf("unexpected verbatim values, duplicate samples or timestamps: %+v", samples)
	}
}
