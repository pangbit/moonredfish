package main

import (
	"encoding/json"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestProcessorEnabledCores(t *testing.T) {
	if strconv.IntSize != 64 {
		t.Skip("the comparison uses the 64-bit Go int contract")
	}
	const prefix = `{"Model":"Synthetic processor","TotalCores":32`
	cases := []struct {
		name   string
		suffix string
		want   string
	}{
		{"enabled_and_total", `,"TotalEnabledCores":24`, "24"},
		{"missing", ``, "null"},
		{"null", `,"TotalEnabledCores":null`, "null"},
		{"zero", `,"TotalEnabledCores":0`, "0"},
		{"beyond_int32", `,"TotalEnabledCores":2147483648`, "2147483648"},
		{"decimal", `,"TotalEnabledCores":24.0`, "invalid"},
		{"string", `,"TotalEnabledCores":"24"`, "invalid"},
		{"overflow", `,"TotalEnabledCores":9223372036854775808`, "invalid"},
	}
	for _, probe := range cases {
		t.Run(probe.name, func(t *testing.T) {
			var processor schemas.Processor
			got := "null"
			if err := json.Unmarshal([]byte(prefix+probe.suffix+"}"), &processor); err != nil {
				got = "invalid"
			} else {
				if processor.Model != "Synthetic processor" || processor.TotalCores == nil || *processor.TotalCores != 32 {
					t.Fatal("expected the processor model and total core count")
				}
				if processor.TotalEnabledCores != nil {
					got = strconv.Itoa(*processor.TotalEnabledCores)
				}
			}
			if got != probe.want {
				t.Fatalf("got %s, want %s", got, probe.want)
			}
		})
	}
}
