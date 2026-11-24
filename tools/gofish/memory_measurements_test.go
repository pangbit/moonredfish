package main

import (
	"encoding/json"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestMemoryInventoryMeasurements(t *testing.T) {
	for _, tc := range []struct {
		device string
		speed  int
	}{
		{"DDR5", 5600},
		{"SDRAM", 133},
	} {
		t.Run(tc.device, func(t *testing.T) {
			body, err := json.Marshal(map[string]any{
				"MemoryDeviceType": tc.device, "OperatingSpeedMhz": tc.speed, "CapacityMiB": 8192,
			})
			if err != nil {
				t.Fatal(err)
			}
			var memory schemas.Memory
			if err := json.Unmarshal(body, &memory); err != nil {
				t.Fatal(err)
			}
			if string(memory.MemoryDeviceType) != tc.device ||
				memory.OperatingSpeedMhz == nil || *memory.OperatingSpeedMhz != tc.speed ||
				memory.CapacityMiB == nil || *memory.CapacityMiB != 8192 {
				t.Fatal("unexpected memory inventory")
			}
		})
	}
	for _, key := range []string{"CapacityMiB", "OperatingSpeedMhz"} {
		for _, number := range []string{"1.5", "3200.0000000000000001"} {
			t.Run(key+"/"+number, func(t *testing.T) {
				var memory schemas.Memory
				if json.Unmarshal([]byte(`{"`+key+`":`+number+`}`), &memory) == nil {
					t.Fatal("expected an error for a fractional measurement")
				}
			})
		}
	}
}
