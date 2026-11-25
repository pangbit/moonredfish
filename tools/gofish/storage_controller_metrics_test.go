package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageControllerMetricsInventory(t *testing.T) {
	const volume = "/redfish/v1/Systems/rack/Storage/array/Volumes/raid"
	const controller = "/redfish/v1/Systems/rack/Storage/array/Controllers/B"
	const metrics = controller + "/Telemetry/errors"
	const payload = `{"Id":"errors","CorrectableECCErrorCount":9007199254740993,"UncorrectableECCErrorCount":0,
	  "CorrectableParityErrorCount":9223372036854775807,"UncorrectableParityErrorCount":null,
	  "LifetimeStartDateTime":"2025-01-01T00:00:00Z","NVMeSMART":{"AvailableSparePercent":99}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		volume:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"Controllers":[{"@odata.id":%q}]}}`, controller)),
		controller: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"B","Metrics":{"@odata.id":%q},"Status":{"State":"Enabled"}}`, metrics)),
		metrics:    driveVolumeReply(http.StatusOK, payload, payload),
	}}
	parent, err := schemas.GetVolume(f, volume)
	if err != nil {
		t.Fatal(err)
	}
	controllers, err := parent.Controllers()
	if err != nil || len(controllers) != 1 {
		t.Fatalf("expected one controller: %+v %v", controllers, err)
	}
	got, err := controllers[0].Metrics()
	if err != nil || got == nil {
		t.Fatalf("expected advertised metrics: %v", err)
	}
	if got.CorrectableECCErrorCount == nil || int64(*got.CorrectableECCErrorCount) != 9007199254740993 ||
		got.UncorrectableECCErrorCount == nil || *got.UncorrectableECCErrorCount != 0 ||
		got.CorrectableParityErrorCount == nil || int64(*got.CorrectableParityErrorCount) != 9223372036854775807 ||
		got.UncorrectableParityErrorCount != nil || got.StateChangeCount != nil ||
		got.LifetimeStartDateTime != "2025-01-01T00:00:00Z" {
		t.Fatalf("unexpected reported counters: %+v", got)
	}
	direct, err := schemas.GetStorageControllerMetrics(f, metrics)
	if err != nil || direct == nil || direct.ID != got.ID ||
		direct.CorrectableParityErrorCount == nil || int64(*direct.CorrectableParityErrorCount) != 9223372036854775807 {
		t.Fatalf("unexpected direct read: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{volume, controller, metrics, metrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
