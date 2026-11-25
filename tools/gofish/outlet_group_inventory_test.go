package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDeclaredOutletGroupMetadata(t *testing.T) {
	const owner = "/redfish/v1/PowerEquipment/site/Rack/B"
	const groups = owner + "/OutletGroups"
	const next = groups + "?$skiptoken=second"
	const b, missing, a = groups + "/B", groups + "/unavailable", groups + "/A"
	aBody := `{"Id":"A","OutletGroupType":"UserDefined","Links":{"Outlets":[],"OutletGroups":null}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"OutletGroups":{"@odata.id":%q},"Outlets":{"@odata.id":%q}}`, groups, owner+"/Receptacles")),
		groups: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, missing, next)),
		next:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","OutletGroupType":"HardwareDefined","Status":{"Health":"Warning"},
			"Links":{"Outlets":[{"@odata.id":%q},{"@odata.id":%q}],"OutletGroups":[{"@odata.id":%q}]},
			"Actions":{"#OutletGroup.PowerControl":{"target":"/redfish/v1/PowerEquipment/Actions/ignored"}}
		}`, owner+"/Receptacles/B", owner+"/Receptacles/A", groups+"/outside")),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		a:       driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	unit, err := schemas.GetPowerDistribution(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := unit.OutletGroups()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" ||
		items[0].OutletGroupType != "HardwareDefined" || items[0].Status.Health != "Warning" ||
		items[1].OutletGroupType != "UserDefined" || items[1].Status.Health != "" {
		t.Fatalf("unexpected advertised outlet group order or metadata: %+v %v", items, err)
	}
	direct, err := schemas.GetOutletGroup(f, a)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("unexpected direct group metadata: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, groups, next, b, missing, a, a}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected readings including a nested group, outlet or action: %v", f.calls)
	}
}
