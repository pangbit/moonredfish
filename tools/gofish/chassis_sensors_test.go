package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestChassisEnvironmentSensors(t *testing.T) {
	const owners = "/redfish/v1/Chassis"
	const chassis = owners + "/rack-4"
	const page = chassis + "/Sensors"
	samples := []struct{ id, kind, unit, reading, health string }{
		{"inlet", "Temperature", "Cel", "23.5", "OK"}, {"exhaust", "Temperature", "Cel", "31", "OK"},
		{"fan", "Rotational", "{rev}/min", "0", "Warning"}, {"power", "Power", "W", "182.75", "OK"},
		{"outlet", "Temperature", "Cel", "null", ""}, {"board", "Temperature", "Cel", "", ""},
	}
	for _, scenario := range []string{"all_readable", "member_404"} {
		t.Run(scenario, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
				schemas.DefaultServiceRoot: driveVolumeReply(200, fmt.Sprintf(`{"Chassis":{"@odata.id":%q}}`, owners)),
				owners:                     driveVolumeReply(200, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, chassis)),
				chassis:                    driveVolumeReply(200, fmt.Sprintf(`{"Id":"rack-4","Status":{"State":"Enabled","Health":"OK","HealthRollup":"Warning"},"Sensors":{"@odata.id":%q},"Thermal":{"@odata.id":%q},"Power":{"@odata.id":%q}}`, page, chassis+"/Thermal", chassis+"/Power")),
			}}
			var members []map[string]string
			wantGETs := []string{schemas.DefaultServiceRoot, owners, chassis, page}
			for _, sample := range samples {
				uri := page + "/" + sample.id
				members = append(members, map[string]string{"@odata.id": uri})
				wantGETs = append(wantGETs, uri)
				body := map[string]any{"Id": sample.id, "ReadingType": sample.kind, "ReadingUnits": sample.unit}
				if sample.reading != "" {
					body["Reading"] = json.RawMessage(sample.reading)
				}
				if sample.health != "" {
					body["Status"] = map[string]string{"Health": sample.health}
				} else if sample.id == "outlet" {
					body["Status"] = map[string]string{"State": "UnavailableOffline"}
				}
				data, err := json.Marshal(body)
				if err != nil {
					t.Fatal(err)
				}
				if scenario == "member_404" && sample.id == "exhaust" {
					f.routes[uri] = driveVolumeReply(404, `{}`)
				} else {
					f.routes[uri] = driveVolumeReply(200, string(data))
				}
			}
			body, err := json.Marshal(map[string]any{"Members": members})
			if err != nil {
				t.Fatal(err)
			}
			f.routes[page] = driveVolumeReply(200, string(body))
			root, err := gofish.ServiceRoot(f)
			if err != nil {
				t.Fatal(err)
			}
			all, err := root.Chassis()
			if err != nil || len(all) != 1 || all[0].ID != "rack-4" || all[0].Status.Health != "OK" || all[0].Status.HealthRollup != "Warning" {
				t.Fatalf("unexpected chassis: %v", err)
			}
			items, err := all[0].Sensors()
			if scenario == "member_404" {
				var partial *schemas.CollectionError
				if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[page+"/exhaust"]) != http.StatusNotFound {
					t.Fatalf("unexpected sensor failures: %v", err)
				}
			} else if err != nil {
				t.Fatal(err)
			}
			var index int
			for _, want := range samples {
				if scenario == "member_404" && want.id == "exhaust" {
					continue
				}
				if index >= len(items) {
					t.Fatalf("missing sensor %s", want.id)
				}
				got := items[index]
				index++
				if got.ID != want.id || string(got.ReadingType) != want.kind || got.ReadingUnits != want.unit || string(got.Status.Health) != want.health {
					t.Fatalf("unexpected data for sensor %s", want.id)
				}
				if want.reading == "" || want.reading == "null" {
					if got.Reading != nil {
						t.Fatalf("%s: expected nil", want.id)
					}
				} else if got.Reading == nil || fmt.Sprint(*got.Reading) != want.reading {
					t.Fatalf("%s: unexpected reading", want.id)
				}
			}
			if index != len(items) {
				t.Fatalf("unexpected extra sensors: %d", len(items)-index)
			}
			slices.Sort(wantGETs)
			slices.Sort(f.calls)
			if !slices.Equal(f.calls, wantGETs) {
				t.Fatalf("GETs = %v, want %v", f.calls, wantGETs)
			}
		})
	}
}

func TestChassisSensorsEmptyOrUnadvertised(t *testing.T) {
	const page = "/redfish/v1/Chassis/rack-4/Sensors"
	for _, tc := range []struct {
		body  string
		calls []string
	}{
		{`{"Thermal":{"@odata.id":"/redfish/v1/Chassis/rack-4/Thermal"}}`, nil},
		{fmt.Sprintf(`{"Thermal":{"@odata.id":"/redfish/v1/Chassis/rack-4/Thermal"},"Sensors":{"@odata.id":%q}}`, page), []string{page}},
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{page: driveVolumeReply(200, `{"Members":[]}`)}}
		var chassis schemas.Chassis
		if err := json.Unmarshal([]byte(tc.body), &chassis); err != nil {
			t.Fatal(err)
		}
		chassis.SetClient(f)
		items, err := chassis.Sensors()
		if err != nil || items != nil || !slices.Equal(f.calls, tc.calls) {
			t.Fatalf("%s: sensors %v, error %v, calls %v", tc.body, items, err, f.calls)
		}
	}
}
