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

func TestLogEntryOriginMetadata(t *testing.T) {
	const entries = "/redfish/v1/Chassis/rack/LogServices/environment/Entries"
	const origin = "/redfish/v1/Chassis/shared/Sensors/outlet"
	for _, tc := range []struct {
		name, body, uri string
		unavailable     bool
	}{
		{"known", fmt.Sprintf(`{"Links":{"OriginOfCondition":{"@odata.id":%q}}}`, origin), origin, false},
		{"retired", fmt.Sprintf(`{"Links":{"OriginOfCondition":{"@odata.id":%q}},"OriginOfConditionUnavailable":true}`, origin), origin, true},
		{"missing", fmt.Sprintf(`{"Links":{"RelatedItem":[{"@odata.id":%q}]}}`, origin), "", false},
		{"null", `{"Links":{"OriginOfCondition":null},"OriginOfConditionUnavailable":null}`, "", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			path := entries + "/" + tc.name
			fixture := &driveVolumeFixture{routes: map[string]*schemas.TestClient{path: driveVolumeReply(200, tc.body)}}
			entry, err := schemas.GetLogEntry(fixture, path)
			if err != nil {
				t.Fatal(err)
			}
			// GoFish stores the URI privately. Its navigation method fetches the target.
			var declared struct {
				Links struct{ OriginOfCondition schemas.Link }
			}
			if err := json.Unmarshal(entry.RawData, &declared); err != nil {
				t.Fatal(err)
			}
			if declared.Links.OriginOfCondition.String() != tc.uri || entry.OriginOfConditionUnavailable != tc.unavailable {
				t.Fatal("unexpected log origin or availability")
			}
			if !slices.Equal(fixture.calls, []string{path}) {
				t.Fatalf("unexpected reads: %v", fixture.calls)
			}
		})
	}
}

func TestLogEntryHistoryMetadata(t *testing.T) {
	const original = "/redfish/v1/Chassis/rack/LogServices/environment/Entries/9"
	const outside = "/redfish/v1/Chassis/bay/LogServices/history/Entries/archived"
	for _, tc := range []struct {
		name, body string
		related    []string
		resolved   bool
	}{
		{"declared", fmt.Sprintf(`{"Resolved":true,"Links":{"RelatedLogEntries":[{"@odata.id":%q},{"@odata.id":%q}]}}`, original, outside), []string{original, outside}, true},
		{"active", `{"Resolved":false,"Links":{"RelatedLogEntries":[]}}`, nil, false},
		{"missing", `{}`, nil, false},
		{"null", `{"Resolved":null}`, nil, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var entry schemas.LogEntry
			if err := json.Unmarshal([]byte(tc.body), &entry); err != nil {
				t.Fatal(err)
			}
			var declared struct {
				Links struct{ RelatedLogEntries schemas.Links }
			}
			if err := json.Unmarshal(entry.RawData, &declared); err != nil {
				t.Fatal(err)
			}
			if entry.Resolved != tc.resolved || !slices.Equal(declared.Links.RelatedLogEntries.ToStrings(), tc.related) {
				t.Fatal("unexpected resolved value or related log entry URIs")
			}
		})
	}
}

func TestLogEntryEventTimestampAndResolution(t *testing.T) {
	const created = "2026-01-06T09:00:00Z"
	const occurred = "2026-01-06T09:57:12.345+01:00"
	const advice = "  Check the inlet reading.\nRecord the result.  "
	for _, tc := range []struct {
		name, body, timestamp, resolution string
	}{
		{"reported", fmt.Sprintf(`{"Created":%q,"EventTimestamp":%q,"Resolution":%q}`, created, occurred, advice), occurred, advice},
		{"omitted", fmt.Sprintf(`{"Created":%q,"Resolved":true}`, created), "", ""},
		{"null time and empty text", fmt.Sprintf(`{"Created":%q,"EventTimestamp":null,"Resolution":""}`, created), "", ""},
		{"empty time and null text", fmt.Sprintf(`{"Created":%q,"EventTimestamp":"","Resolution":null}`, created), "", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var entry schemas.LogEntry
			if err := json.Unmarshal([]byte(tc.body), &entry); err != nil {
				t.Fatal(err)
			}
			if entry.Created != created || entry.EventTimestamp != tc.timestamp || entry.Resolution != tc.resolution {
				t.Fatalf("created=%q event=%q resolution=%q", entry.Created, entry.EventTimestamp, entry.Resolution)
			}
		})
	}
}

func TestLogEntrySELGenerator(t *testing.T) {
	const inlet = "/redfish/v1/Chassis/rack/Sensors/inlet"
	const outlet = "/redfish/v1/Chassis/rack/Sensors/outlet"
	for _, tc := range []struct{ name, fields, generator, origin string }{
		{"first", fmt.Sprintf(`"GeneratorId":"0X002a","Links":{"OriginOfCondition":{"@odata.id":%q}}`, outlet), "0X002a", outlet},
		{"second", fmt.Sprintf(`"GeneratorId":"0x00B4","Links":{"OriginOfCondition":{"@odata.id":%q}}`, inlet), "0x00B4", inlet},
		{"origin only", fmt.Sprintf(`"Links":{"OriginOfCondition":{"@odata.id":%q}}`, inlet), "", inlet},
		{"generator only", `"GeneratorId":"0x0000"`, "0x0000", ""},
		{"null generator", `"GeneratorId":null`, "", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var entry schemas.LogEntry
			body := `{"EntryType":"SEL","SensorNumber":0,` + tc.fields + "}"
			if err := json.Unmarshal([]byte(body), &entry); err != nil {
				t.Fatal(err)
			}
			var declared struct {
				Links struct{ OriginOfCondition schemas.Link }
			}
			if err := json.Unmarshal(entry.RawData, &declared); err != nil {
				t.Fatal(err)
			}
			if entry.SensorNumber == nil || *entry.SensorNumber != 0 || entry.GeneratorID != tc.generator || declared.Links.OriginOfCondition.String() != tc.origin {
				t.Fatalf("unexpected sensor number, generator or origin in %s", tc.name)
			}
		})
	}
}

func TestLogEntrySELSensorFields(t *testing.T) {
	zero, powerSensor := 0, 37
	for _, tc := range []struct {
		name, body string
		number     *int
		sensorType schemas.SensorType
	}{
		{"fan zero", `{"EntryType":"SEL","MessageId":"Example.1.0.SensorObservation","SensorNumber":0,"SensorType":"Fan"}`, &zero, schemas.FanSensorType},
		{"power supply", `{"EntryType":"SEL","MessageId":"Example.1.0.SensorObservation","SensorNumber":37,"SensorType":"Power Supply / Converter"}`, &powerSensor, schemas.PowerSupplyConverterSensorType},
		{"omitted", `{"EntryType":"SEL","MessageId":"Example.1.0.FanSpeed"}`, nil, ""},
		{"null number", `{"EntryType":"SEL","SensorNumber":null,"SensorType":"Temperature"}`, nil, schemas.TemperatureSensorType},
		{"null type", `{"EntryType":"SEL","SensorNumber":0,"SensorType":null}`, &zero, ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var entry schemas.LogEntry
			if err := json.Unmarshal([]byte(tc.body), &entry); err != nil {
				t.Fatal(err)
			}
			if entry.EntryType != schemas.SELLogEntryType || entry.SensorType != tc.sensorType {
				t.Fatalf("entry type=%q sensor type=%q", entry.EntryType, entry.SensorType)
			}
			if (entry.SensorNumber == nil) != (tc.number == nil) || (tc.number != nil && *entry.SensorNumber != *tc.number) {
				t.Fatalf("unexpected SensorNumber in %s", tc.body)
			}
		})
	}
}

func TestLogEntryEventIDPresence(t *testing.T) {
	zero, other := 0, 37
	for _, tc := range []struct {
		name, body, eventID string
		groupID             *int
	}{
		{"omitted", `{"Id":"10","MessageId":"Example.1.0.Observation"}`, "", nil},
		{"empty ID, null group", `{"EventId":"","EventGroupId":null}`, "", nil},
		{"null ID, group zero", `{"EventId":null,"EventGroupId":0}`, "", &zero},
		{"reported", `{"EventId":"ev-0007","EventGroupId":37}`, "ev-0007", &other},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var entry schemas.LogEntry
			if err := json.Unmarshal([]byte(tc.body), &entry); err != nil {
				t.Fatal(err)
			}
			if entry.EventID != tc.eventID || (entry.EventGroupID == nil) != (tc.groupID == nil) ||
				(tc.groupID != nil && *entry.EventGroupID != *tc.groupID) {
				t.Fatalf("unexpected event identifiers for %s", tc.body)
			}
		})
	}
}

func TestLogEntryReportedCodeAndType(t *testing.T) {
	for _, tc := range []struct {
		name, body string
		code       schemas.LogEntryCode
		eventType  schemas.EventType
	}{
		{"SEL code", `{"EntryType":"SEL","EntryCode":"Upper Critical - going high"}`, schemas.UpperCriticalgoinghighLogEntryCode, ""},
		{"legacy event type", `{"EntryType":"Event","EventType":"StatusChange"}`, "", schemas.StatusChangeEventType},
		{"SEL category only", `{"EntryType":"SEL","Severity":"Warning","MessageId":"Example.1.0.ThresholdCrossed"}`, "", ""},
		{"event category only", `{"EntryType":"Event","Severity":"Warning","MessageId":"Example.1.0.ThresholdCrossed"}`, "", ""},
		{"empty code", `{"EntryCode":"","EventType":null}`, "", ""},
		{"empty type", `{"EntryCode":null,"EventType":""}`, "", ""},
		{"unlisted strings", `{"EntryType":"SEL","EntryCode":"Example Code","EventType":"ExampleEvent"}`, "Example Code", "ExampleEvent"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var entry schemas.LogEntry
			if err := json.Unmarshal([]byte(tc.body), &entry); err != nil {
				t.Fatal(err)
			}
			if entry.EntryCode != tc.code || entry.EventType != tc.eventType {
				t.Fatalf("entry code=%q event type=%q", entry.EntryCode, entry.EventType)
			}
		})
	}
}

func TestEventLogInventory(t *testing.T) {
	for _, tc := range []struct{ kind, id string }{{"Chassis", "rack"}, {"Systems", "node"}} {
		t.Run(tc.kind, func(t *testing.T) { checkEventLogInventory(t, tc.kind, tc.id) })
	}
}

func checkEventLogInventory(t *testing.T, kind, id string) {
	t.Helper()
	owners := "/redfish/v1/" + kind
	owner := owners + "/" + id
	services := owner + "/LogServices"
	service := services + "/environment"
	entries := service + "/Entries"
	link := func(uri string) map[string]string { return map[string]string{"@odata.id": uri} }
	page := func(uris ...string) map[string]any {
		members := make([]map[string]string, 0, len(uris))
		for _, uri := range uris {
			members = append(members, link(uri))
		}
		return map[string]any{"Members": members}
	}
	first := page(entries+"/9", entries+"/unavailable")
	first["Members@odata.nextLink"] = entries + "?$skip=2"
	resources := map[string]any{
		schemas.DefaultServiceRoot: map[string]any{kind: link(owners)},
		owners:                     page(owner),
		owner:                      map[string]any{"Id": id, "LogServices": link(services)},
		services:                   page(services+"/unavailable", service),
		service:                    map[string]any{"Id": "environment", "Entries": link(entries)},
		entries:                    first,
		entries + "?$skip=2":       page(entries + "/2"),
		entries + "/9":             map[string]any{"Id": "9", "EntryType": "Event", "EventId": "ev-0007", "EventGroupId": 0, "Created": "2026-01-06T09:00:00Z", "Severity": "Warning", "Message": "Inlet temperature above range."},
		entries + "/2":             map[string]any{"Id": "2", "EntryType": "Event", "EventId": "ev-0007", "EventGroupId": 0, "Created": "2026-01-06T09:05:00Z", "Severity": "OK", "Message": "Inlet temperature returned to range."},
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		services + "/unavailable": driveVolumeReply(404, `{}`),
		entries + "/unavailable":  driveVolumeReply(404, `{}`),
	}}
	for uri, body := range resources {
		data, err := json.Marshal(body)
		if err != nil {
			t.Fatal(err)
		}
		f.routes[uri] = driveVolumeReply(200, string(data))
	}
	checkFailure := func(err error, uri string) {
		t.Helper()
		var partial *schemas.CollectionError
		if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[uri]) != http.StatusNotFound {
			t.Fatalf("expected one 404 at %s: %v", uri, err)
		}
	}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	var logs []*schemas.LogService
	if kind == "Chassis" {
		items, readErr := root.Chassis()
		if readErr != nil || len(items) != 1 {
			t.Fatalf("unexpected chassis: %v, %v", items, readErr)
		}
		logs, err = items[0].LogServices()
	} else {
		items, readErr := root.Systems()
		if readErr != nil || len(items) != 1 {
			t.Fatalf("unexpected systems: %v, %v", items, readErr)
		}
		logs, err = items[0].LogServices()
	}
	checkFailure(err, services+"/unavailable")
	if len(logs) != 1 || logs[0].ID != "environment" {
		t.Fatalf("unexpected logs: %v", logs)
	}
	items, err := logs[0].Entries()
	checkFailure(err, entries+"/unavailable")
	if len(items) != 2 {
		t.Fatalf("unexpected entries: %v", items)
	}
	for i, want := range []struct{ id, created, severity, message string }{
		{"9", "2026-01-06T09:00:00Z", "Warning", "Inlet temperature above range."},
		{"2", "2026-01-06T09:05:00Z", "OK", "Inlet temperature returned to range."},
	} {
		got := items[i]
		if got.EventID != "ev-0007" || got.EventGroupID == nil || *got.EventGroupID != 0 {
			t.Fatalf("unexpected event identifiers for entry %s", got.ID)
		}
		if got.ID != want.id || got.Created != want.created || string(got.Severity) != want.severity || got.Message != want.message {
			t.Fatalf("unexpected entry at index %d: %v", i, got)
		}
	}
}
