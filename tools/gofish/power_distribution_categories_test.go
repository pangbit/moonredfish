package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDeclaredFacilityDistributionCategories(t *testing.T) {
	const equipment = "/redfish/v1/PowerEquipment/site"
	const shelves, buses, gear, transfers = equipment + "/Shelves", equipment + "/Buses", equipment + "/Switches", equipment + "/Transfer"
	const next = shelves + "?$skiptoken=second"
	const b, missing, a = shelves + "/B", shelves + "/unavailable", shelves + "/A"
	const eb, sg, ts = buses + "/B", gear + "/B", transfers + "/B"
	collection := func(uri string) *schemas.TestClient {
		return driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, uri))
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		equipment: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"PowerShelves":{"@odata.id":%q},"ElectricalBuses":{"@odata.id":%q},
			"Switchgear":{"@odata.id":%q},"TransferSwitches":{"@odata.id":%q},"RackPDUs":{"@odata.id":%q}
		}`, shelves, buses, gear, transfers, equipment+"/Rack")),
		shelves:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, missing, next)),
		next:      collection(a),
		b:         driveVolumeReply(http.StatusOK, `{"Id":"B","EquipmentType":"PowerShelf","PowerCapacityVA":12000}`),
		missing:   driveVolumeReply(http.StatusNotFound, `{}`),
		a:         driveVolumeReply(http.StatusOK, `{"Id":"A","PowerCapacityVA":null}`),
		buses:     collection(eb),
		eb:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"B","@odata.id":%q,"EquipmentType":"Bus","PowerCapacityVA":0}`, eb)),
		gear:      collection(sg),
		sg:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"B","@odata.id":%q,"EquipmentType":"Switchgear"}`, sg)),
		transfers: collection(ts),
		ts: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","@odata.id":%q,"EquipmentType":"AutomaticTransferSwitch",
			"Mains":{"@odata.id":%q},"Actions":{"#PowerDistribution.TransferControl":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}
		}`, ts, ts+"/Mains")),
	}}
	owner, err := schemas.GetPowerEquipment(f, equipment)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.PowerShelves()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" ||
		items[0].EquipmentType != "PowerShelf" || items[0].PowerCapacityVA == nil || *items[0].PowerCapacityVA != 12000 ||
		items[1].EquipmentType != "" || items[1].PowerCapacityVA != nil {
		t.Fatalf("unexpected paginated shelf declarations: %+v %v", items, err)
	}
	for _, want := range []struct {
		list func() ([]*schemas.PowerDistribution, error)
		uri  string
		kind schemas.PowerEquipmentType
	}{
		{owner.ElectricalBuses, eb, "Bus"}, {owner.Switchgear, sg, "Switchgear"}, {owner.TransferSwitches, ts, "AutomaticTransferSwitch"},
	} {
		result, err := want.list()
		if err != nil || len(result) != 1 || result[0].ID != "B" || result[0].ODataID != want.uri || result[0].EquipmentType != want.kind {
			t.Fatalf("unexpected separate equipment resources: %+v %v", result, err)
		}
		if want.kind == "Bus" && (result[0].PowerCapacityVA == nil || *result[0].PowerCapacityVA != 0) {
			t.Fatalf("expected the bus's explicitly reported zero rating: %+v", result)
		}
	}
	actual := slices.Clone(f.calls)
	expected := []string{equipment, shelves, next, b, missing, a, buses, eb, gear, sg, transfers, ts}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected requests including any unrelated equipment, circuit or action: %v", f.calls)
	}
}
