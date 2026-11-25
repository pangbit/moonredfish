package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPowerSubsystemBudgetSummary(t *testing.T) {
	const chassis = "/redfish/v1/Chassis/rack"
	const power = chassis + "/PowerSubsystem/current"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		chassis: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PowerSubsystem":{"@odata.id":%q}}`, power)),
		power: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "CapacityWatts":1500.5,"Allocation":{"AllocatedWatts":1100.25,"RequestedWatts":1300},
		  "Status":{"State":"Enabled","Health":"OK","HealthRollup":"Warning"},
		  "PowerSupplies":{"@odata.id":%q},"Batteries":{"@odata.id":%q}
		}`, power+"/PowerSupplies", power+"/Batteries")),
	}}
	rack, err := schemas.GetChassis(f, chassis)
	if err != nil {
		t.Fatal(err)
	}
	subsystem, err := rack.PowerSubsystem()
	if err != nil || subsystem == nil {
		t.Fatalf("expected declared power subsystem: %v", err)
	}
	if subsystem.CapacityWatts == nil || *subsystem.CapacityWatts != 1500.5 ||
		subsystem.Allocation.AllocatedWatts == nil || *subsystem.Allocation.AllocatedWatts != 1100.25 ||
		subsystem.Allocation.RequestedWatts == nil || *subsystem.Allocation.RequestedWatts != 1300 ||
		subsystem.Status.State != "Enabled" || subsystem.Status.Health != "OK" || subsystem.Status.HealthRollup != "Warning" {
		t.Fatalf("unexpected distinct budgets or status: %+v", subsystem)
	}
	if !slices.Equal(f.calls, []string{chassis, power}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
