package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestReservoirDeclaredComponents(t *testing.T) {
	const owner = "/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/B"
	const parts, filters = owner + "/PartCatalog", owner + "/Strainers"
	const image, unavailable, strainer = parts + "/image", filters + "/unavailable", filters + "/B"
	const source = strainer + "/Sensors/pressure"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Assembly":{"@odata.id":%q,"Id":"parts","Assemblies":[{"MemberId":"0","Model":"Demo vessel part","BinaryDataURI":%q}]},
			"Filters":{"@odata.id":%q}
		}`, parts, image, filters)),
		parts:       driveVolumeReply(http.StatusOK, `{"Id":"parts","Assemblies":[{"MemberId":"0","Model":"Demo live vessel part"}]}`),
		filters:     driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}]}`, unavailable, strainer)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		strainer:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"B","ServiceHours":0,"DeltaLiquidPressurekPa":{"Reading":0.25,"DataSourceUri":%q}}`, source)),
	}}
	reservoir, err := schemas.GetReservoir(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	inline, err := reservoir.Assembly()
	if err != nil || inline == nil || len(inline.Assemblies) != 1 ||
		inline.Assemblies[0].Model != "Demo vessel part" || inline.Assemblies[0].BinaryDataURI != image ||
		!slices.Equal(f.calls, []string{owner}) {
		t.Fatalf("expected local part catalog only: %+v %v %v", inline, err, f.calls)
	}
	items, err := reservoir.Filters()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 1 || items[0].ID != "B" || items[0].ServiceHours == nil || *items[0].ServiceHours != 0 ||
		items[0].DeltaLiquidPressurekPa.Reading == nil || *items[0].DeltaLiquidPressurekPa.Reading != 0.25 ||
		items[0].DeltaLiquidPressurekPa.DataSourceURI != source {
		t.Fatalf("unexpected declared filters: %+v %v", items, err)
	}
	live, err := reservoir.Assembly()
	if err != nil || live == nil || len(live.Assemblies) != 1 || live.Assemblies[0].Model != "Demo live vessel part" {
		t.Fatalf("expected declared part catalog after inline first use: %+v %v", live, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, filters, unavailable, strainer, parts}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
