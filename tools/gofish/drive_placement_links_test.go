package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveDeclaredEnclosureAndStorageSubsystem(t *testing.T) {
	const disk = "/redfish/v1/Chassis/origin/Drives/0"
	const enclosure = "/redfish/v1/Chassis/storage-shelf/0"
	const storage = "/redfish/v1/Systems/storage-host/Storage/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		disk: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Links":{
			"Chassis":{"@odata.id":%q},"Storage":{"@odata.id":%q},"Volumes":[{"@odata.id":%q}]}}`,
			disk, enclosure, storage, storage+"/Volumes/unrequested")),
		enclosure: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","ChassisType":"StorageEnclosure",
			"Drives":{"@odata.id":%q}}`, enclosure, enclosure+"/Drives")),
		storage: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Status":{"Health":"Warning"},
			"Links":{"Enclosures":[{"@odata.id":"/redfish/v1/Chassis/unrequested"}]},"Volumes":{"@odata.id":%q}}`,
			storage, storage+"/Volumes")),
	}}
	owner, err := schemas.GetDrive(f, disk)
	if err != nil || !slices.Equal(f.calls, []string{disk}) {
		t.Fatalf("unexpected drive or implicit requests: %+v %v %v", owner, err, f.calls)
	}
	place, err := owner.Chassis()
	if err != nil || place == nil || place.ODataID != enclosure || place.ChassisType != "StorageEnclosure" ||
		!slices.Equal(f.calls, []string{disk, enclosure}) {
		t.Fatalf("unexpected physical owner or nested GET: %+v %v %v", place, err, f.calls)
	}
	array, err := owner.Storage()
	if err != nil || array == nil || array.ODataID != storage || array.ID != place.ID || array.Status.Health != "Warning" ||
		!slices.Equal(f.calls, []string{disk, enclosure, storage}) {
		t.Fatalf("unexpected separate storage subsystem or nested GET: %+v %v %v", array, err, f.calls)
	}
}

func TestDrivePlacementDoesNotInferAndKeepsDeclaredFailure(t *testing.T) {
	const disk = "/redfish/v1/Chassis/origin/Drives/0"
	const unavailable = "/redfish/v1/Chassis/origin/Drives/1"
	const target = "/redfish/v1/Systems/other/Storage/unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		disk: driveVolumeReply(http.StatusOK, `{"Chassis":{"@odata.id":"/redfish/v1/Chassis/origin"},
			"Links":{"Storage":null,"Volumes":[{"@odata.id":"/redfish/v1/Systems/other/Storage/0/Volumes/0"}]}}`),
		unavailable: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"Storage":{"@odata.id":%q}}}`, target)),
		target:      driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic array unavailable"}}`),
	}}
	first, err := schemas.GetDrive(f, disk)
	if err != nil {
		t.Fatal(err)
	}
	place, placeErr := first.Chassis()
	array, arrayErr := first.Storage()
	if placeErr != nil || place != nil || arrayErr != nil || array != nil || !slices.Equal(f.calls, []string{disk}) {
		t.Fatalf("unexpected inferred placement: %+v %v %+v %v %v", place, placeErr, array, arrayErr, f.calls)
	}
	second, err := schemas.GetDrive(f, unavailable)
	if err != nil {
		t.Fatal(err)
	}
	array, err = second.Storage()
	if array != nil || status(err) != http.StatusNotFound || !slices.Equal(f.calls, []string{disk, unavailable, target}) {
		t.Fatalf("declared failure was hidden or extra reads occurred: %+v %v %v", array, err, f.calls)
	}
}
