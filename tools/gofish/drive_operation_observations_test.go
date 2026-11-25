package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveReportsOperationObservationsWithoutTasks(t *testing.T) {
	const uri = "/redfish/v1/Chassis/rack/Drives/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"Operations":[
			{"Operation":"Rebuild","OperationName":"Reported earlier name","PercentageComplete":0,
			 "AssociatedTask":{"@odata.id":"/redfish/v1/TaskService/Tasks/unrequested"}},
			{"OperationName":"Legacy verify","PercentageComplete":null},
			{"Operation":"VendorWork","PercentageComplete":101}]}`),
	}}
	drive, err := schemas.GetDrive(f, uri)
	if err != nil || drive == nil || len(drive.Operations) != 3 {
		t.Fatalf("unexpected observations: %+v %v", drive, err)
	}
	a, b, c := drive.Operations[0], drive.Operations[1], drive.Operations[2]
	if a.Operation != "Rebuild" || a.OperationName != "Reported earlier name" || a.PercentageComplete == nil ||
		*a.PercentageComplete != 0 || b.Operation != "" || b.OperationName != "Legacy verify" || b.PercentageComplete != nil ||
		c.Operation != "VendorWork" || c.PercentageComplete == nil || *c.PercentageComplete != 101 ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected operation fields or task request: %+v %+v %+v %v", a, b, c, f.calls)
	}
}

func TestDriveOperationProgressIsUnsignedAndSeparate(t *testing.T) {
	const missing = "/redfish/v1/Chassis/rack/Drives/0"
	const unset = "/redfish/v1/Chassis/rack/Drives/1"
	const empty = "/redfish/v1/Chassis/rack/Drives/2"
	const invalid = "/redfish/v1/Chassis/rack/Drives/3"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{}`),
		unset:   driveVolumeReply(http.StatusOK, `{"Operations":null}`),
		empty:   driveVolumeReply(http.StatusOK, `{"Operations":[]}`),
		invalid: driveVolumeReply(http.StatusOK, `{"Operations":[{"PercentageComplete":-1}]}`),
	}}
	for _, uri := range []string{missing, unset} {
		drive, err := schemas.GetDrive(f, uri)
		if err != nil || drive == nil || drive.Operations != nil {
			t.Fatalf("unexpected inferred operations for %s: %+v %v", uri, drive, err)
		}
	}
	drive, err := schemas.GetDrive(f, empty)
	if err != nil || drive == nil || drive.Operations == nil || len(drive.Operations) != 0 {
		t.Fatalf("unexpected empty operations: %+v %v", drive, err)
	}
	_, err = schemas.GetDrive(f, invalid)
	if err == nil || !slices.Equal(f.calls, []string{missing, unset, empty, invalid}) {
		t.Fatalf("unexpected acceptance of a negative value or side request: %v %v", err, f.calls)
	}
}
