package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveDeclaredActiveAndApplicableSoftwareImages(t *testing.T) {
	const disk = "/redfish/v1/Chassis/rack/Drives/0"
	const active = "/redfish/v1/UpdateService/FirmwareInventory/current"
	const first = "/redfish/v1/UpdateService/FirmwareInventory/available-A"
	const absent = "/redfish/v1/UpdateService/FirmwareInventory/unavailable"
	const second = "/redfish/v1/UpdateService/FirmwareInventory/available-B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		disk: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"ActiveSoftwareImage":{"@odata.id":%q},
			"SoftwareImages":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}}`, active, first, absent, second)),
		active: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"current","Version":"01.02",
			"Updateable":false,"RelatedItem":[{"@odata.id":"/redfish/v1/Chassis/rack/Drives/unrequested"}]}`, active)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"available-A","Version":"02.01",
			"Updateable":true,"ImageURI":"https://example.invalid/not-a-download"}`, first)),
		absent: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic software inventory unavailable"}}`),
		second: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"available-B","Version":null,
			"Status":{"Health":"Warning"}}`, second)),
	}}
	owner, err := schemas.GetDrive(f, disk)
	if err != nil || !slices.Equal(f.calls, []string{disk}) {
		t.Fatalf("unexpected owner or implicit software request: %+v %v %v", owner, err, f.calls)
	}
	current, err := owner.ActiveSoftwareImage()
	if err != nil || current == nil || current.ODataID != active || current.Version != "01.02" ||
		current.Updateable || !slices.Equal(f.calls, []string{disk, active}) {
		t.Fatalf("unexpected active metadata or related-item request: %+v %v %v", current, err, f.calls)
	}
	images, err := owner.SoftwareImages()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound ||
		len(images) != 2 || images[0].ODataID != first || images[0].Version != "02.01" || !images[0].Updateable ||
		images[1].ODataID != second || images[1].Version != "" || images[1].Updateable {
		t.Fatalf("unexpected image metadata, order or 404: %+v %v", images, err)
	}
	got := slices.Clone(f.calls[2:])
	want := []string{first, absent, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected related item or non-metadata request: %v", f.calls)
	}
}

func TestDriveActiveFirmwareIsNotInferredFromAvailableImages(t *testing.T) {
	const disk = "/redfish/v1/Chassis/rack/Drives/0"
	const second = "/redfish/v1/Chassis/rack/Drives/1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		disk: driveVolumeReply(http.StatusOK, `{
			"SoftwareImages":[{"@odata.id":"/redfish/v1/UpdateService/FirmwareInventory/top-only"}],
			"Links":{"ActiveSoftwareImage":null}
		}`),
		second: driveVolumeReply(http.StatusOK, `{"Links":{"SoftwareImages":[{"@odata.id":"/redfish/v1/UpdateService/FirmwareInventory/available"}]}}`),
	}}
	owner, err := schemas.GetDrive(f, disk)
	if err != nil {
		t.Fatal(err)
	}
	active, activeErr := owner.ActiveSoftwareImage()
	images, imagesErr := owner.SoftwareImages()
	if activeErr != nil || active != nil || imagesErr != nil || len(images) != 0 || !slices.Equal(f.calls, []string{disk}) {
		t.Fatalf("unexpected inferred active or applicable metadata: %+v %v %+v %v %v", active, activeErr, images, imagesErr, f.calls)
	}
	withCandidates, err := schemas.GetDrive(f, second)
	if err != nil {
		t.Fatal(err)
	}
	active, err = withCandidates.ActiveSoftwareImage()
	if err != nil || active != nil || !slices.Equal(f.calls, []string{disk, second}) {
		t.Fatalf("unexpected inferred candidate or GET: %+v %v %v", active, err, f.calls)
	}
}
