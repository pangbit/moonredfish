package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestManagerDeclaredActiveAndApplicableSoftwareImages(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const active = "/redfish/v1/UpdateService/FirmwareInventory/manager-current"
	const first = "/redfish/v1/UpdateService/FirmwareInventory/manager-available-A"
	const missing = "/redfish/v1/UpdateService/FirmwareInventory/unavailable"
	const second = "/redfish/v1/UpdateService/FirmwareInventory/manager-available-B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"FirmwareVersion":"vendor-man-01",
			"ManagerDiagnosticData":{"@odata.id":%q},"Links":{"ActiveSoftwareImage":{"@odata.id":%q},
				"SoftwareImages":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}}`,
			manager+"/unrequested-diag", active, first, missing, second)),
		active: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"manager-current",
			"Version":"07.009","Updateable":false,"RelatedItem":[{"@odata.id":%q}]}`, active, manager)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"manager-available-A",
			"Version":"08.0","Updateable":true,"ImageURI":"https://example.invalid/no-binary"}`, first)),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic manager firmware unavailable"}}`),
		second:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"manager-available-B","Version":null}`, second)),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil || owner == nil || owner.FirmwareVersion != "vendor-man-01" || !slices.Equal(f.calls, []string{manager}) {
		t.Fatalf("unexpected manager or implicit firmware request: %+v %v %v", owner, err, f.calls)
	}
	current, err := owner.ActiveSoftwareImage()
	if err != nil || current == nil || current.ODataID != active || current.Version != "07.009" || current.Updateable ||
		!slices.Equal(f.calls, []string{manager, active}) {
		t.Fatalf("unexpected active metadata or nested request: %+v %v %v", current, err, f.calls)
	}
	items, err := owner.SoftwareImages()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[0].Version != "08.0" || !items[0].Updateable ||
		items[1].ODataID != second || items[1].Version != "" || items[1].Updateable {
		t.Fatalf("unexpected applicable metadata, order or 404: %+v %v", items, err)
	}
	got := slices.Clone(f.calls[2:])
	want := []string{first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected diagnostics, related item or payload request: %v", f.calls)
	}
}

func TestManagerFirmwareDoesNotInferActiveImage(t *testing.T) {
	const a = "/redfish/v1/Managers/a"
	const b = "/redfish/v1/Managers/b"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		a: driveVolumeReply(http.StatusOK, `{"FirmwareVersion":"08.0",
			"Links":{"SoftwareImages":[{"@odata.id":"/redfish/v1/UpdateService/FirmwareInventory/preferred"}]}}`),
		b: driveVolumeReply(http.StatusOK, `{"SoftwareImages":[{"@odata.id":"/redfish/v1/UpdateService/FirmwareInventory/preferred"}],
			"Links":{"ActiveSoftwareImage":null}}`),
	}}
	one, err := schemas.GetManager(f, a)
	if err != nil {
		t.Fatal(err)
	}
	two, err := schemas.GetManager(f, b)
	if err != nil {
		t.Fatal(err)
	}
	x, xErr := one.ActiveSoftwareImage()
	y, yErr := two.ActiveSoftwareImage()
	applicable, aErr := two.SoftwareImages()
	if xErr != nil || x != nil || yErr != nil || y != nil || aErr != nil || len(applicable) != 0 ||
		!slices.Equal(f.calls, []string{a, b}) {
		t.Fatalf("unexpected inferred metadata: %+v %v %+v %v %+v %v %v", x, xErr, y, yErr, applicable, aErr, f.calls)
	}
}
