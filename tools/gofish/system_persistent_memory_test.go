package main

import (
	"encoding/json"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSystemPersistentMemory(t *testing.T) {
	cases := []struct {
		name    string
		summary string
		want    string
	}{
		{"volatile_and_persistent", `{"TotalSystemMemoryGiB":192.5,"TotalSystemPersistentMemoryGiB":32.25}`, "32.25"},
		{"missing_summary", ``, "null"},
		{"null_summary", `null`, "null"},
		{"missing_capacity", `{"TotalSystemMemoryGiB":192.5}`, "null"},
		{"null_capacity", `{"TotalSystemMemoryGiB":192.5,"TotalSystemPersistentMemoryGiB":null}`, "null"},
		{"zero", `{"TotalSystemMemoryGiB":192.5,"TotalSystemPersistentMemoryGiB":0}`, "0"},
		{"string", `{"TotalSystemMemoryGiB":192.5,"TotalSystemPersistentMemoryGiB":"32.25"}`, "invalid"},
		{"boolean", `{"TotalSystemMemoryGiB":192.5,"TotalSystemPersistentMemoryGiB":true}`, "invalid"},
	}
	for _, probe := range cases {
		t.Run(probe.name, func(t *testing.T) {
			body := "{}"
			if probe.summary != "" {
				body = `{"MemorySummary":` + probe.summary + "}"
			}
			var system schemas.ComputerSystem
			got := "null"
			if err := json.Unmarshal([]byte(body), &system); err != nil {
				got = "invalid"
			} else {
				summary := system.MemorySummary
				wantVolatile := probe.summary != "" && probe.summary != "null"
				volatile := summary.TotalSystemMemoryGiB
				if (volatile != nil) != wantVolatile || (volatile != nil && *volatile != 192.5) {
					t.Fatal("unexpected volatile memory capacity")
				}
				if persistent := summary.TotalSystemPersistentMemoryGiB; persistent != nil {
					got = strconv.FormatFloat(*persistent, 'g', -1, 64)
				}
			}
			if got != probe.want {
				t.Fatalf("got %s, want %s", got, probe.want)
			}
		})
	}
}
