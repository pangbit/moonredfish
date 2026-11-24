package main

import (
	"encoding/json"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSystemLogicalProcessorCount(t *testing.T) {
	if strconv.IntSize != 64 {
		t.Skip("the comparison uses the 64-bit Go uint contract")
	}
	cases := []struct {
		name    string
		summary string
		want    string
	}{
		{"physical_and_logical", `{"Count":2,"LogicalProcessorCount":64}`, "64"},
		{"missing_summary", ``, "null"},
		{"null_summary", `null`, "null"},
		{"missing_count", `{"Count":2}`, "null"},
		{"null_count", `{"Count":2,"LogicalProcessorCount":null}`, "null"},
		{"zero", `{"Count":2,"LogicalProcessorCount":0}`, "0"},
		{"uint64_max", `{"Count":2,"LogicalProcessorCount":18446744073709551615}`, "18446744073709551615"},
		{"negative", `{"Count":2,"LogicalProcessorCount":-1}`, "invalid"},
		{"decimal", `{"Count":2,"LogicalProcessorCount":64.0}`, "invalid"},
		{"overflow", `{"Count":2,"LogicalProcessorCount":18446744073709551616}`, "invalid"},
	}
	for _, probe := range cases {
		t.Run(probe.name, func(t *testing.T) {
			body := "{}"
			if probe.summary != "" {
				body = `{"ProcessorSummary":` + probe.summary + "}"
			}
			var system schemas.ComputerSystem
			got := "null"
			if err := json.Unmarshal([]byte(body), &system); err != nil {
				got = "invalid"
			} else {
				wantPhysical := probe.summary != "" && probe.summary != "null"
				physical := system.ProcessorSummary.Count
				if (physical != nil) != wantPhysical || (physical != nil && *physical != 2) {
					t.Fatal("unexpected physical processor count")
				}
				if logical := system.ProcessorSummary.LogicalProcessorCount; logical != nil {
					got = strconv.FormatUint(uint64(*logical), 10)
				}
			}
			if got != probe.want {
				t.Fatalf("got %s, want %s", got, probe.want)
			}
		})
	}
}
