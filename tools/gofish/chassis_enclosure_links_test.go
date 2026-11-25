package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisDeclaredDirectParentAndChildren(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const tray = "/redfish/v1/Chassis/Inventory/tray"
	const unavailable = "/redfish/v1/Chassis/Inventory/unavailable"
	const sled = "/redfish/v1/Chassis/Inventory/sled"
	trayBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"tray","ChassisType":"Enclosure","Links":{
		"ContainedBy":{"@odata.id":%q},"Contains":[{"@odata.id":"/redfish/v1/Chassis/grandchild"}]}
	}`, tray, rack)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"rack","ChassisType":"Rack","Links":{
			"Contains":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"ContainedBy":{"@odata.id":"/redfish/v1/Chassis/floor"}}
		}`, rack, tray, unavailable, sled)),
		tray:        driveVolumeReply(http.StatusOK, trayBody, trayBody),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic chassis unavailable"}}`),
		sled:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"sled","ChassisType":"Sled"}`, sled)),
	}}
	origin, err := schemas.GetChassis(f, tray)
	if err != nil || !slices.Equal(f.calls, []string{tray}) {
		t.Fatalf("unexpected origin or implicit GET: %+v %v %v", origin, err, f.calls)
	}
	parent, err := origin.ContainedBy()
	if err != nil || parent == nil || parent.ODataID != rack || parent.ChassisType != "Rack" ||
		!slices.Equal(f.calls, []string{tray, rack}) {
		t.Fatalf("unexpected direct parent or extra GET: %+v %v %v", parent, err, f.calls)
	}
	children, err := parent.Contains()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(children) != 2 || children[0].ODataID != tray || children[1].ODataID != sled {
		t.Fatalf("unexpected direct child order or 404 identity: %+v %v", children, err)
	}
	reverse, err := children[1].ContainedBy()
	actual := slices.Clone(f.calls[2:])
	expected := []string{tray, unavailable, sled}
	slices.Sort(actual)
	slices.Sort(expected)
	if err != nil || reverse != nil || !slices.Equal(actual, expected) {
		t.Fatalf("unexpected reverse inference or transitive GET: %+v %v %v", reverse, err, f.calls)
	}
}

func TestChassisNoInferredEnclosureFromURIOrFacility(t *testing.T) {
	const id = "/redfish/v1/Chassis/rack/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		id: driveVolumeReply(http.StatusOK, `{
			"Contains":[{"@odata.id":"/redfish/v1/Chassis/0"}],
			"Links":{"ContainedBy":null,"Contains":null,"Facility":{"@odata.id":"/redfish/v1/Facilities/site"}}
		}`),
	}}
	chassis, err := schemas.GetChassis(f, id)
	if err != nil {
		t.Fatal(err)
	}
	parent, errParent := chassis.ContainedBy()
	children, errChildren := chassis.Contains()
	if parent != nil || errParent != nil || len(children) != 0 || errChildren != nil || !slices.Equal(f.calls, []string{id}) {
		t.Fatalf("unexpected inferred enclosure or GET: %+v %v %+v %v %v", parent, errParent, children, errChildren, f.calls)
	}
}
