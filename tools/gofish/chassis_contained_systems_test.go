package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisDirectlyContainedSystems(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const a = "/redfish/v1/Systems/node-a"
	const b = "/redfish/v1/Systems/node-b"
	const unavailable = "/redfish/v1/Systems/unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{
				"ComputerSystems":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
				"Contains":[{"@odata.id":"/redfish/v1/Chassis/tray"}]
		}}`, a, unavailable, b)),
		a: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"node-a","Status":{"Health":"OK"}}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"node-b","Status":{"Health":"Warning"},
			"Links":{"Chassis":[{"@odata.id":%q},{"@odata.id":"/redfish/v1/Chassis/tray"}]}
		}`, b, rack)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic system unavailable"}}`),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil || !slices.Equal(f.calls, []string{rack}) {
		t.Fatalf("unexpected owner or implicit GET: %+v %v %v", chassis, err, f.calls)
	}
	items, err := chassis.ComputerSystems()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != a || items[0].Status.Health != "OK" ||
		items[1].ODataID != b || items[1].Status.Health != "Warning" {
		t.Fatalf("unexpected direct systems or per-URI failure: %+v %v", items, err)
	}
	reverse, err := items[0].Chassis()
	actual := slices.Clone(f.calls[1:])
	expected := []string{a, unavailable, b}
	slices.Sort(actual)
	slices.Sort(expected)
	if err != nil || len(reverse) != 0 || !slices.Equal(actual, expected) {
		t.Fatalf("unexpected inferred association or traversal: %+v %v %v", reverse, err, f.calls)
	}
}

func TestChassisAbsentSystemsDoNotOpenChildren(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack: driveVolumeReply(http.StatusOK, `{
			"ComputerSystems":[{"@odata.id":"/redfish/v1/Systems/other"}],
			"Links":{"Contains":[{"@odata.id":"/redfish/v1/Chassis/tray"}]}
		}`),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	items, err := chassis.ComputerSystems()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{rack}) {
		t.Fatalf("unexpected guessed system or child read: %+v %v %v", items, err, f.calls)
	}
}
