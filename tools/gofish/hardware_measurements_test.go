package main

import (
	"encoding/json"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestHardwareSpeedReadings(t *testing.T) {
	t.Run("processor clock", func(t *testing.T) {
		var cpu schemas.Processor
		if err := json.Unmarshal([]byte(`{"MaxSpeedMHz":3600}`), &cpu); err != nil ||
			cpu.MaxSpeedMHz == nil || *cpu.MaxSpeedMHz != 3600 {
			t.Fatal("expected a maximum clock speed of 3600 MHz")
		}
		// The pinned Processor decoder uses toInt even for fractional numbers.
		for _, value := range []string{"3600.5", "3600.0000000000000001"} {
			if err := json.Unmarshal([]byte(`{"MaxSpeedMHz":`+value+`}`), &cpu); err != nil ||
				cpu.MaxSpeedMHz == nil || *cpu.MaxSpeedMHz != 3600 {
				t.Fatalf("expected GoFish to report 3600 for %s", value)
			}
		}
	})
	t.Run("legacy fan", func(t *testing.T) {
		var thermal schemas.Thermal
		if err := json.Unmarshal([]byte(`{"Fans":[{"Reading":1400,"ReadingUnits":"RPM"}]}`), &thermal); err != nil ||
			len(thermal.Fans) != 1 || thermal.Fans[0].Reading == nil || *thermal.Fans[0].Reading != 1400 {
			t.Fatal("expected a legacy fan speed of 1400 RPM")
		}
		if json.Unmarshal([]byte(`{"Fans":[{"Reading":1400.5,"ReadingUnits":"RPM"}]}`), &thermal) == nil {
			t.Fatal("expected a fractional legacy fan speed to fail")
		}
	})
	t.Run("modern fan", func(t *testing.T) {
		var fan schemas.Fan
		if err := json.Unmarshal([]byte(`{"SpeedPercent":{"Reading":42.5}}`), &fan); err != nil ||
			fan.SpeedPercent.Reading == nil || *fan.SpeedPercent.Reading != 42.5 {
			t.Fatal("expected a modern fan speed of 42.5 percent")
		}
	})
}
