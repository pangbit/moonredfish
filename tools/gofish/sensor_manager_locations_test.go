package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReportedSensorAndManagerLocations(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const board = rack + "/Sensors/board"
	const probe = rack + "/Sensors/probe"
	const bmc = "/redfish/v1/Managers/bmc"
	const standby = "/redfish/v1/Managers/standby"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:    driveVolumeReply(http.StatusOK, `{"Location":{"PartLocation":{"ServiceLabel":"RACK-4"},"PartLocationContext":"Room 4"}}`),
		board:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Location":{"PartLocation":{"ServiceLabel":" TS 1 "},"PartLocationContext":"Board edge"},"RelatedItem":[{"@odata.id":%q}]}`, rack)),
		probe:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PhysicalContext":"SystemBoard","RelatedItem":[{"@odata.id":%q}]}`, board)),
		bmc:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Location":{"PartLocation":{"ServiceLabel":"BMC 2"},"PartLocationContext":"Rear tray"},"Links":{"ManagerInChassis":{"@odata.id":%q}}}`, rack)),
		standby: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"ManagerInChassis":{"@odata.id":%q}}}`, rack)),
	}}
	check := func(uri string, loc schemas.Location, label, context string) {
		t.Helper()
		if loc.PartLocation.ServiceLabel != label || loc.PartLocationContext != context {
			t.Errorf("%s: got %q, %q; want %q, %q", uri, loc.PartLocation.ServiceLabel, loc.PartLocationContext, label, context)
		}
	}
	for _, tc := range []struct{ uri, label, context string }{{board, " TS 1 ", "Board edge"}, {probe, "", ""}} {
		s, err := schemas.GetSensor(f, tc.uri)
		if err != nil {
			t.Fatal(err)
		}
		check(tc.uri, s.Location, tc.label, tc.context)
	}
	for _, tc := range []struct{ uri, label, context string }{{bmc, "BMC 2", "Rear tray"}, {standby, "", ""}} {
		m, err := schemas.GetManager(f, tc.uri)
		if err != nil {
			t.Fatal(err)
		}
		check(tc.uri, m.Location, tc.label, tc.context)
	}
	if !slices.Equal(f.calls, []string{board, probe, bmc, standby}) {
		t.Fatalf("unexpected reads: %v", f.calls)
	}
}
