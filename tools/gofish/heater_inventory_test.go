package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestThermalSubsystemHeaterInventory(t *testing.T) {
	const rack = "/redfish/v1/Chassis/rack"
	const thermal = rack + "/ThermalSubsystem"
	const heaters = thermal + "/LocalHeaters/current"
	const page2 = heaters + "?$skiptoken=next"
	const first, missing, last = heaters + "/B", heaters + "/unavailable", heaters + "/A"
	const cpu = "/redfish/v1/Systems/node/Processors/cpu0"
	aBody := `{"Id":"A","Model":"Demo board heater","PhysicalContext":"SystemBoard","HotPluggable":null,"Status":{"Health":"Warning"}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		rack:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ThermalSubsystem":{"@odata.id":%q}}`, thermal)),
		thermal: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Heaters":{"@odata.id":%q}}`, heaters)),
		heaters: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, page2)),
		page2:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
		  "Id":"B","Manufacturer":"Demo vendor","Model":"Demo CPU heater","PartNumber":"DEMO-HEATER-B",
		  "SparePartNumber":"DEMO-HEATER-SP","SerialNumber":"SYNTHETIC-HEATER-B","PhysicalContext":"CPU",
		  "HotPluggable":false,"Status":{"State":"Enabled","Health":"OK"},"Links":{"Processors":[{"@odata.id":%q}]},
		  "Metrics":{"@odata.id":%q},"Assembly":{"@odata.id":%q}
		}`, cpu, first+"/Metrics", first+"/Assembly")),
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
	items, err := subsystem.Heaters()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected missing heater URI: %v", err)
	}
	if len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" {
		t.Fatalf("unexpected heater order: %+v", items)
	}
	b, a := items[0], items[1]
	if b.Manufacturer != "Demo vendor" || b.Model != "Demo CPU heater" || b.PartNumber != "DEMO-HEATER-B" ||
		b.SparePartNumber != "DEMO-HEATER-SP" || b.SerialNumber != "SYNTHETIC-HEATER-B" ||
		b.PhysicalContext != "CPU" || b.HotPluggable || b.Status.Health != "OK" || b.Status.State != "Enabled" ||
		a.Model != "Demo board heater" || a.PhysicalContext != "SystemBoard" || a.HotPluggable ||
		a.Status.Health != "Warning" {
		t.Fatalf("unexpected heater metadata: %+v %+v", b, a)
	}
	direct, err := schemas.GetHeater(f, last)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("expected direct heater read: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{rack, thermal, heaters, page2, first, missing, last, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
