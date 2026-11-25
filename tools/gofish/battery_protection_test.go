package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestBatteryProtectedComponents(t *testing.T) {
	const battery = "/redfish/v1/Chassis/rack/PowerSubsystem/Batteries/B"
	const memory = "/redfish/v1/Systems/node/Memory/"
	const controllers = "/redfish/v1/Systems/node/Storage/raid/Controllers/"
	const missingMemory, missingController = memory + "unavailable", controllers + "unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		battery: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Links":{"Memory":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
		  "StorageControllers":[{"@odata.id":%q},{"@odata.id":%q}]}
		}`, memory+"B", missingMemory, memory+"A", controllers+"A", missingController)),
		memory + "B":      driveVolumeReply(http.StatusOK, `{"Id":"B","DeviceLocator":"B1"}`),
		memory + "A":      driveVolumeReply(http.StatusOK, `{"Id":"A","DeviceLocator":"A1"}`),
		controllers + "A": driveVolumeReply(http.StatusOK, `{"Id":"A","Model":"Demo RAID controller"}`),
		missingMemory:     driveVolumeReply(http.StatusNotFound, `{}`),
		missingController: driveVolumeReply(http.StatusNotFound, `{}`),
	}}
	backup, err := schemas.GetBattery(f, battery)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(f.calls, []string{battery}) {
		t.Fatalf("battery lookup followed a protected component: %v", f.calls)
	}
	mods, err := backup.Memory()
	var memoryFailure *schemas.CollectionError
	if !errors.As(err, &memoryFailure) || len(memoryFailure.Failures) != 1 ||
		status(memoryFailure.Failures[missingMemory]) != http.StatusNotFound {
		t.Fatalf("expected the missing memory member: %v", err)
	}
	ctls, err := backup.StorageControllers()
	var controllerFailure *schemas.CollectionError
	if !errors.As(err, &controllerFailure) || len(controllerFailure.Failures) != 1 ||
		status(controllerFailure.Failures[missingController]) != http.StatusNotFound {
		t.Fatalf("expected the missing controller member: %v", err)
	}
	if len(mods) != 2 || mods[0].DeviceLocator != "B1" || mods[1].DeviceLocator != "A1" ||
		len(ctls) != 1 || ctls[0].Model != "Demo RAID controller" {
		t.Fatalf("unexpected protected items: %+v %+v", mods, ctls)
	}
	actual := slices.Clone(f.calls)
	expected := []string{battery, memory + "B", missingMemory, memory + "A", controllers + "A", missingController}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
