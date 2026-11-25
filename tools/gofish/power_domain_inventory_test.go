package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFacilityDeclaredPowerDomainCollection(t *testing.T) {
	const facility = "/redfish/v1/Facilities/catalog/B"
	const catalog = facility + "/Power/Inventory"
	const page = catalog + "?cursor=next"
	const primary = catalog + "/B"
	const unavailable = catalog + "/unavailable"
	const secondary = catalog + "/A"
	secondaryBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"A","Name":"Demo secondary domain",
		"Status":{"Health":null,"State":"VendorStandby"}}`, secondary)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		facility: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"PowerDomains":{"@odata.id":%q},
			"Links":{"ContainsFacilities":[{"@odata.id":"/redfish/v1/Facilities/other"}]}}`, catalog)),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],
			"Members@odata.nextLink":%q}`, primary, unavailable, page)),
		page: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, secondary)),
		primary: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","Name":"Demo primary domain",
			"Status":{"Health":"OK","HealthRollup":"Warning","State":"Enabled"},
			"Links":{"RackPDUs":[{"@odata.id":"/redfish/v1/PowerEquipment/RackPDUs/0"}]}}`, primary)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic domain unavailable"}}`),
		secondary:   driveVolumeReply(http.StatusOK, secondaryBody, secondaryBody),
	}}
	owner, err := schemas.GetFacility(f, facility)
	if err != nil || !slices.Equal(f.calls, []string{facility}) {
		t.Fatalf("unexpected owner or implicit requests: %+v %v %v", owner, err, f.calls)
	}
	items, err := owner.PowerDomains()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != primary || items[0].Name != "Demo primary domain" ||
		items[0].Status.Health != "OK" || items[0].Status.HealthRollup != "Warning" || items[0].Status.State != "Enabled" ||
		items[1].ODataID != secondary || items[1].Status.Health != "" || items[1].Status.State != "VendorStandby" {
		t.Fatalf("unexpected report, order or per-URI failure: %+v %v", items, err)
	}
	actual := slices.Clone(f.calls[1:])
	expected := []string{catalog, page, primary, unavailable, secondary}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected equipment or unadvertised collection GET: %v", f.calls)
	}
	direct, err := schemas.GetPowerDomain(f, secondary)
	if err != nil || direct == nil || direct.ODataID != secondary || len(f.calls) != 7 || f.calls[6] != secondary {
		t.Fatalf("unexpected direct domain read: %+v %v %v", direct, err, f.calls)
	}
}

func TestFacilityAbsentPowerDomainsDoesNotFallback(t *testing.T) {
	const facility = "/redfish/v1/Facilities/catalog/B"
	const catalog = facility + "/Power/Inventory"
	const domain = catalog + "/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		facility: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"PowerDomains":{"@odata.id":%q}}}`, catalog)),
		catalog:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, domain)),
		domain:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Status":null}`, domain)),
	}}
	owner, err := schemas.GetFacility(f, facility)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.PowerDomains()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{facility}) {
		t.Fatalf("unexpected fallback domain or GET: %+v %v %v", items, err, f.calls)
	}
	direct, err := schemas.ListReferencedPowerDomains(f, catalog)
	if err != nil || len(direct) != 1 || direct[0].ODataID != domain ||
		!slices.Equal(f.calls, []string{facility, catalog, domain}) {
		t.Fatalf("unexpected supplied collection read: %+v %v %v", direct, err, f.calls)
	}
}
