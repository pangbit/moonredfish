package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestDeclaredFacilityCollectionSummary(t *testing.T) {
	const catalog = "/redfish/v1/Facilities/catalog"
	const page = catalog + "?cursor=next"
	const building = catalog + "/B"
	const missing = catalog + "/unavailable"
	const future = catalog + "/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Facilities":{"@odata.id":%q}}`, catalog)),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q
		}`, building, missing, page)),
		page: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, future)),
		building: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"B","Name":"Demo building","FacilityType":"Building",
			"Status":{"Health":"OK","HealthRollup":"Warning","State":"Enabled"},
			"EnvironmentMetrics":{"@odata.id":%q},"Links":{"ContainsChassis":[{"@odata.id":"/redfish/v1/Chassis/rack"}]}
		}`, building, building+"/Environment")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic facility unavailable"}}`),
	}}
	futureBody := fmt.Sprintf(`{
		"@odata.id":%q,"Id":"A","FacilityType":"VendorStructure","Status":{"Health":null},"PowerDomains":{"@odata.id":%q}
	}`, future, future+"/PowerDomains")
	f.routes[future] = driveVolumeReply(http.StatusOK, futureBody, futureBody)
	root, err := gofish.ServiceRoot(f)
	if err != nil || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot}) {
		t.Fatalf("unexpected service root or implicit GET: %+v %v %v", root, err, f.calls)
	}
	items, err := root.Facilities()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != building || items[0].Name != "Demo building" ||
		items[0].FacilityType != "Building" || items[0].Status.Health != "OK" ||
		items[0].Status.HealthRollup != "Warning" || items[0].Status.State != "Enabled" ||
		items[1].ODataID != future || items[1].FacilityType != "VendorStructure" || items[1].Status.Health != "" {
		t.Fatalf("unexpected facility order, status or 404: %+v %v", items, err)
	}
	expected := []string{catalog, page, building, missing, future}
	actual := slices.Clone(f.calls[1:])
	slices.Sort(expected)
	slices.Sort(actual)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected related equipment or query: %v", f.calls)
	}
	direct, err := schemas.GetFacility(f, future)
	if err != nil || direct == nil || direct.ODataID != future || len(f.calls) != 7 || f.calls[6] != future {
		t.Fatalf("unexpected direct read: %+v %v %v", direct, err, f.calls)
	}
}

func TestSavedFacilityLocation(t *testing.T) {
	const base = "/redfish/v1/Facilities/"
	f := savedComputeFixture(t, "power-cooling-locations")
	for _, tc := range []struct{ id, label, context string }{
		{"floor-demo", "FLOOR-02", "Demo wing B"},
		{"room-demo", "", ""},
		{"annex-demo", "", ""},
	} {
		facility, err := schemas.GetFacility(f, base+tc.id)
		if err != nil {
			t.Fatal(err)
		}
		if facility.Location.PartLocation.ServiceLabel != tc.label || facility.Location.PartLocationContext != tc.context {
			t.Errorf("unexpected saved location for %s", tc.id)
		}
	}
	if !slices.Equal(f.calls, []string{base + "floor-demo", base + "room-demo", base + "annex-demo"}) {
		t.Fatalf("unexpected facility reads: %v", f.calls)
	}
}

func TestMissingServiceFacilitiesDoesNotFallback(t *testing.T) {
	const catalog = "/redfish/v1/Facilities/known"
	const room = catalog + "/room"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, room)),
		room:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"room","FacilityType":"Room"}`, room)),
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, `{
			"Links":{"Facilities":{"@odata.id":"/redfish/v1/Facilities/catalog"}}
		}`),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	items, err := root.Facilities()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot}) {
		t.Fatalf("unexpected guessed catalog or member: %+v %v %v", items, err, f.calls)
	}
	supplied, err := schemas.ListReferencedFacilitys(f, catalog)
	if err != nil || len(supplied) != 1 || supplied[0].ODataID != room ||
		supplied[0].FacilityType != "Room" || !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, catalog, room}) {
		t.Fatalf("unexpected supplied collection result: %+v %v %v", supplied, err, f.calls)
	}
}
