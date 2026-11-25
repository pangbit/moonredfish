package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisDirectModernFanAndPowerSupplyLinks(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const fan = "/redfish/v1/Chassis/shared/Fans/0"
	const missing = "/redfish/v1/Chassis/shared/Fans/unavailable"
	const standby = "/redfish/v1/Chassis/shared/Fans/1"
	const supply = "/redfish/v1/Chassis/shared/PowerSupplies/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
			"Fans":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"PowerSupplies":[{"@odata.id":%q}]}}`, fan, missing, standby, supply)),
		fan: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0",
			"SpeedPercent":{"Reading":0},"Assembly":{"@odata.id":%q}}`, fan, fan+"/Assembly")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic fan unavailable"}}`),
		standby: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1","SpeedPercent":{"Reading":null}}`, standby)),
		supply: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","PowerCapacityWatts":800,
			"Status":{"Health":"Warning"},"Metrics":{"@odata.id":%q}}`, supply, supply+"/Metrics")),
	}}
	owner, err := schemas.GetChassis(f, rack)
	if err != nil || !slices.Equal(f.calls, []string{rack}) {
		t.Fatalf("unexpected chassis or implicit component GET: %+v %v %v", owner, err, f.calls)
	}
	fans, err := owner.Fans()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(fans) != 2 || fans[0].ODataID != fan || fans[0].SpeedPercent.Reading == nil || *fans[0].SpeedPercent.Reading != 0 ||
		fans[1].ODataID != standby || fans[1].SpeedPercent.Reading != nil {
		t.Fatalf("unexpected fan order, reading or 404: %+v %v", fans, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{fan, missing, standby}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected assembly or nested GET: %v", f.calls)
	}
	psus, err := owner.PowerSupplies()
	if err != nil || len(psus) != 1 || psus[0].ODataID != supply || psus[0].ID != fans[0].ID ||
		psus[0].PowerCapacityWatts == nil || *psus[0].PowerCapacityWatts != 800 || psus[0].Status.Health != "Warning" ||
		!slices.Equal(f.calls[4:], []string{supply}) {
		t.Fatalf("unexpected separate supply observation or extra GET: %+v %v %v", psus, err, f.calls)
	}
}

func TestChassisFanAndSupplyLinksDoNotProbeSubsystems(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, `{
			"ThermalManagedByParent":true,"PoweredByParent":true,
			"Thermal":{"@odata.id":"/redfish/v1/Chassis/rack/Thermal"},
			"ThermalSubsystem":{"@odata.id":"/redfish/v1/Chassis/rack/ThermalSubsystem"},
			"Power":{"@odata.id":"/redfish/v1/Chassis/rack/Power"},
			"PowerSubsystem":{"@odata.id":"/redfish/v1/Chassis/rack/PowerSubsystem"},
			"Links":{"ContainedBy":{"@odata.id":"/redfish/v1/Chassis/parent"},"PowerSupplies":null}
		}`),
	}}
	owner, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	fans, fanErr := owner.Fans()
	psus, psuErr := owner.PowerSupplies()
	if fanErr != nil || len(fans) != 0 || psuErr != nil || len(psus) != 0 || !slices.Equal(f.calls, []string{rack}) {
		t.Fatalf("unexpected fallback or additional GET: %+v %v %+v %v %v", fans, fanErr, psus, psuErr, f.calls)
	}
}
