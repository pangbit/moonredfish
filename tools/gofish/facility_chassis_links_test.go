package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFacilityAndChassisDeclarePlacementSeparately(t *testing.T) {
	const facilityURI = "/redfish/v1/Facilities/catalog/B"
	const rack = "/redfish/v1/Chassis/rack"
	const unavailable = "/redfish/v1/Chassis/unavailable"
	const enclosure = "/redfish/v1/Chassis/enclosure"
	rackBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"rack","ChassisType":"Rack","Links":{
		"Facility":{"@odata.id":%q},"Contains":[{"@odata.id":"/redfish/v1/Chassis/tray"}]}
	}`, rack, facilityURI)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		facilityURI: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","FacilityType":"Building","Links":{
			"ContainsChassis":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"ContainsFacilities":[{"@odata.id":"/redfish/v1/Facilities/catalog/A"}]}
		}`, facilityURI, enclosure, unavailable, rack)),
		rack:        driveVolumeReply(http.StatusOK, rackBody, rackBody),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic chassis unavailable"}}`),
		enclosure:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"enclosure","ChassisType":"Enclosure"}`, enclosure)),
	}}
	owner, err := schemas.GetChassis(f, rack)
	if err != nil || !slices.Equal(f.calls, []string{rack}) {
		t.Fatalf("unexpected owner or automatic related GET: %+v %v %v", owner, err, f.calls)
	}
	place, err := owner.Facility()
	if err != nil || place == nil || place.ODataID != facilityURI || place.FacilityType != "Building" ||
		!slices.Equal(f.calls, []string{rack, facilityURI}) {
		t.Fatalf("unexpected facility or related reads: %+v %v %v", place, err, f.calls)
	}
	chassis, err := place.ContainsChassis()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(chassis) != 2 || chassis[0].ODataID != enclosure || chassis[0].ChassisType != "Enclosure" || chassis[1].ODataID != rack {
		t.Fatalf("unexpected enclosure order or partial failure: %+v %v", chassis, err)
	}
	reverse, err := chassis[0].Facility()
	actual := slices.Clone(f.calls[2:])
	expected := []string{enclosure, unavailable, rack}
	slices.Sort(actual)
	slices.Sort(expected)
	if err != nil || reverse != nil || !slices.Equal(actual, expected) {
		t.Fatalf("unexpected inferred, descendant or other GET: %+v %v %v", reverse, err, f.calls)
	}
}

func TestFacilityLinksDoNotFollowParentOrDescendantFallbacks(t *testing.T) {
	const place = "/redfish/v1/Facilities/catalog/B"
	const tray = "/redfish/v1/Chassis/tray"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		place: driveVolumeReply(http.StatusOK, `{"Links":{"ContainsFacilities":[{"@odata.id":"/redfish/v1/Facilities/catalog/A"}]}}`),
		tray: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Facility":{"@odata.id":%q},
			"Links":{"ContainedBy":{"@odata.id":"/redfish/v1/Chassis/rack"}}}`, place)),
	}}
	chassis, err := schemas.GetChassis(f, tray)
	if err != nil {
		t.Fatal(err)
	}
	facility, err := schemas.GetFacility(f, place)
	if err != nil {
		t.Fatal(err)
	}
	parent, parentErr := chassis.Facility()
	enclosures, enclosureErr := facility.ContainsChassis()
	if parent != nil || parentErr != nil || len(enclosures) != 0 || enclosureErr != nil ||
		!slices.Equal(f.calls, []string{tray, place}) {
		t.Fatalf("unexpected inferred facility or chassis: %+v %v %+v %v %v", parent, parentErr, enclosures, enclosureErr, f.calls)
	}
}
