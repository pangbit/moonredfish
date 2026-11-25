package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestThermalSubsystemFilterInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const thermal = rack + "/ThermalSubsystem"
	const filters = thermal + "/LiquidFilters/current"
	const page2 = filters + "?$skiptoken=opaque-2"
	const first, missing, last = filters + "/B", filters + "/unavailable", filters + "/A"
	const sensor = rack + "/Sensors/filter-pressure"
	aBody := `{"Id":"A","ServiceHours":0,"RatedServiceHours":null,"Status":{"Health":"Warning"}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalSubsystem":{"@odata.id":%q}}`, thermal)),
		thermal: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Filters":{"@odata.id":%q}}`, filters)),
		filters: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, page2)),
		page2:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","Manufacturer":"Demo vendor","Model":"Demo coolant filter","PartNumber":"DEMO-FILT-B",
		  "SparePartNumber":"DEMO-FILT-SP","SerialNumber":"SYNTHETIC-FILTER-B","PhysicalContext":"Filter",
		  "ServiceHours":1200.5,"RatedServiceHours":5000,"ServicedDate":"2025-01-01T00:00:00Z",
		  "DeltaLiquidPressurekPa":{"Reading":1.45,"DataSourceUri":%q},
		  "Replaceable":true,"HotPluggable":false,"Status":{"Health":"OK"}
		}`, sensor)),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		last:    driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	chassis, err := schemas.GetChassis(f, rack)
	if err != nil {
		t.Fatal(err)
	}
	subsystem, err := chassis.ThermalSubsystem()
	if err != nil {
		t.Fatal(err)
	}
	items, err := subsystem.Filters()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected the unavailable filter failure: %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected filter order: %+v", items)
	}
	b, a := items[0], items[1]
	delta := b.DeltaLiquidPressurekPa
	if b.ServiceHours == nil || *b.ServiceHours != 1200.5 ||
		b.RatedServiceHours == nil || *b.RatedServiceHours != 5000 ||
		a.ServiceHours == nil || *a.ServiceHours != 0 || a.RatedServiceHours != nil ||
		delta.Reading == nil || *delta.Reading != 1.45 || delta.DataSourceURI != sensor ||
		b.Manufacturer != "Demo vendor" || b.Model != "Demo coolant filter" || b.PartNumber != "DEMO-FILT-B" ||
		b.SparePartNumber != "DEMO-FILT-SP" || b.SerialNumber != "SYNTHETIC-FILTER-B" ||
		b.ServicedDate != "2025-01-01T00:00:00Z" || b.PhysicalContext != "Filter" ||
		!b.Replaceable || b.HotPluggable || b.Status.Health != "OK" || a.Status.Health != "Warning" {
		t.Fatalf("unexpected selected readings or metadata: %+v %+v", b, a)
	}
	direct, err := schemas.GetFilter(f, last)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("expected direct filter read: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{rack, thermal, filters, page2, first, missing, last, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
