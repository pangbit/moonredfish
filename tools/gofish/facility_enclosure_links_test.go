package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFacilityDeclaredImmediateParentAndChildren(t *testing.T) {
	const building = "/redfish/v1/Facilities/catalog/B"
	const room = "/redfish/v1/Facilities/Inventory/room"
	const unavailable = "/redfish/v1/Facilities/Inventory/unavailable"
	const floor = "/redfish/v1/Facilities/Inventory/floor"
	roomBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"room","FacilityType":"Room","Links":{
		"ContainedByFacility":{"@odata.id":%q},"ContainsFacilities":[{"@odata.id":"/redfish/v1/Facilities/room-next"}]}
	}`, room, building)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		building: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","FacilityType":"Building",
			"Links":{"ContainedByFacility":{"@odata.id":"/redfish/v1/Facilities/campus"},
				"ContainsFacilities":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
				"ContainsChassis":[{"@odata.id":"/redfish/v1/Chassis/rack"}]}
		}`, building, room, unavailable, floor)),
		room:        driveVolumeReply(http.StatusOK, roomBody, roomBody),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic child facility unavailable"}}`),
		floor:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"floor","FacilityType":"Floor","Status":{"Health":"Warning"}}`, floor)),
	}}
	start, err := schemas.GetFacility(f, room)
	if err != nil || !slices.Equal(f.calls, []string{room}) {
		t.Fatalf("unexpected start or implicit GET: %+v %v %v", start, err, f.calls)
	}
	parent, err := start.ContainedByFacility()
	if err != nil || parent == nil || parent.ODataID != building || parent.FacilityType != "Building" ||
		!slices.Equal(f.calls, []string{room, building}) {
		t.Fatalf("unexpected declared parent or extra GET: %+v %v %v", parent, err, f.calls)
	}
	children, err := parent.ContainsFacilities()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(children) != 2 || children[0].ODataID != room || children[1].ODataID != floor || children[1].Status.Health != "Warning" {
		t.Fatalf("unexpected direct children or 404: %+v %v", children, err)
	}
	reverse, err := children[1].ContainedByFacility()
	actual := slices.Clone(f.calls[2:])
	expected := []string{room, unavailable, floor}
	slices.Sort(actual)
	slices.Sort(expected)
	if err != nil || reverse != nil || !slices.Equal(actual, expected) {
		t.Fatalf("unexpected inferred or transitive facility: %+v %v %v", reverse, err, f.calls)
	}
}

func TestFacilityDoesNotInferParentOrChildren(t *testing.T) {
	const room = "/redfish/v1/Facilities/site/room"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		room: driveVolumeReply(http.StatusOK, `{
			"ContainsFacilities":[{"@odata.id":"/redfish/v1/Facilities/elsewhere"}],
			"Links":{"ContainedByFacility":null,"ContainsChassis":[{"@odata.id":"/redfish/v1/Chassis/rack"}]}
		}`),
	}}
	owner, err := schemas.GetFacility(f, room)
	if err != nil {
		t.Fatal(err)
	}
	parent, parentErr := owner.ContainedByFacility()
	children, childrenErr := owner.ContainsFacilities()
	if parent != nil || parentErr != nil || len(children) != 0 || childrenErr != nil || !slices.Equal(f.calls, []string{room}) {
		t.Fatalf("unexpected inferred or nested read: %+v %v %+v %v %v", parent, parentErr, children, childrenErr, f.calls)
	}
}
