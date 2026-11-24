package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisFanInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const subsystem = rack + "/ThermalSubsystem"
	const fans = subsystem + "/Fans"
	const next = fans + "?$skip=2"
	const first, missing, last = fans + "/B", fans + "/unavailable", fans + "/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:      driveVolumeReply(200, fmt.Sprintf(`{"ThermalSubsystem":{"@odata.id":%q}}`, subsystem)),
		subsystem: driveVolumeReply(200, fmt.Sprintf(`{"Fans":{"@odata.id":%q}}`, fans)),
		fans:      driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:      driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first:     driveVolumeReply(200, `{"Id":"B","SpeedPercent":{"Reading":42.5},"Status":{"Health":"OK"}}`),
		missing:   driveVolumeReply(404, `{}`),
		last:      driveVolumeReply(200, `{"Id":"A","SpeedPercent":{"Reading":0},"Status":{"Health":"Warning"}}`),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	thermal, err := chassis.ThermalSubsystem()
	if err != nil || thermal == nil {
		t.Fatalf("thermal subsystem: %v, %v", thermal, err)
	}
	items, err := thermal.Fans()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(items) != 2 {
		t.Fatalf("expected two readable fans, got %d", len(items))
	}
	for i, want := range []struct {
		id      string
		health  schemas.Health
		percent float64
	}{{"B", "OK", 42.5}, {"A", "Warning", 0}} {
		item := items[i]
		if item.ID != want.id || item.Status.Health != want.health {
			t.Fatalf("member %d: id=%q health=%q", i, item.ID, item.Status.Health)
		}
		// The subsystem returns ThermalFan. Decode the same response with the modern Fan schema for SpeedPercent.
		var modern schemas.Fan
		if err := json.Unmarshal(item.RawData, &modern); err != nil {
			t.Fatal(err)
		}
		if modern.SpeedPercent.Reading == nil || *modern.SpeedPercent.Reading != want.percent {
			t.Fatalf("fan %s: expected %v percent", want.id, want.percent)
		}
	}
}
