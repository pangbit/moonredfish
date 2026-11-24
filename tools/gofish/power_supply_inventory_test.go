package main

import (
	"errors"
	"fmt"
	"net/http"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisPowerSupplyInventory(t *testing.T) {
	const chassis = "/redfish/v1/Chassis/rack"
	const subsystem = chassis + "/PowerSubsystem"
	const supplies = subsystem + "/PowerSupplies"
	const next = supplies + "?$skip=2"
	const first, missing, last = supplies + "/B", supplies + "/unavailable", supplies + "/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		chassis:   driveVolumeReply(200, fmt.Sprintf(`{"Id":"rack","PowerSubsystem":{"@odata.id":%q}}`, subsystem)),
		subsystem: driveVolumeReply(200, fmt.Sprintf(`{"Id":"PowerSubsystem","PowerSupplies":{"@odata.id":%q}}`, supplies)),
		supplies:  driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:      driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first:     driveVolumeReply(200, `{"Id":"B","PowerCapacityWatts":1600,"Status":{"State":"Enabled","Health":"OK"}}`),
		missing:   driveVolumeReply(404, `{}`),
		last:      driveVolumeReply(200, `{"Id":"A","PowerCapacityWatts":750.5,"Status":{"State":"Enabled","Health":"Warning"}}`),
	}}
	rack, err := schemas.GetChassis(f, chassis)
	if err != nil {
		t.Fatal(err)
	}
	power, err := rack.PowerSubsystem()
	if err != nil || power == nil {
		t.Fatalf("power subsystem: %v, %v", power, err)
	}
	items, err := power.PowerSupplies()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(items) != 2 {
		t.Fatalf("expected 2 readable power supplies, got %d", len(items))
	}
	for i, want := range []struct {
		id     string
		watts  float32
		health schemas.Health
	}{{"B", 1600, "OK"}, {"A", 750.5, "Warning"}} {
		got := items[i]
		if got.ID != want.id || got.PowerCapacityWatts == nil || *got.PowerCapacityWatts != want.watts ||
			got.Status.State != "Enabled" || got.Status.Health != want.health {
			t.Fatalf("supply %d: id=%q capacity=%v status=%+v", i, got.ID, got.PowerCapacityWatts, got.Status)
		}
	}
}
