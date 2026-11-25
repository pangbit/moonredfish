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

func TestExistingJobProgressInventory(t *testing.T) {
	const service = "/redfish/v1/JobService"
	const jobs = service + "/History/current"
	const next = jobs + "?$skiptoken=second"
	const b, absent, a, c = jobs + "/B", jobs + "/unavailable", jobs + "/A", jobs + "/C"
	aBody := `{"Id":"A","JobState":"Completed","JobStatus":"OK","PercentComplete":null,"StartTime":"2026-01-06T09:00:00Z","EndTime":"2026-01-06T09:05:00Z"}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"JobService":{"@odata.id":%q},"Tasks":{"@odata.id":"/redfish/v1/TaskService"}}`, service)),
		service:                    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Jobs":{"@odata.id":%q}}`, jobs)),
		jobs:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, absent, next)),
		next:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}]}`, a, c)),
		b: driveVolumeReply(http.StatusOK, `{
			"Id":"B","JobState":"Running","JobStatus":"Warning","PercentComplete":0,"StartTime":"2026-01-06T10:00:00Z",
			"Steps":{"@odata.id":"/redfish/v1/JobService/History/current/B/Steps"},
			"Links":{"Executor":{"@odata.id":"/redfish/v1/JobService/Executors/demo"}},
			"Actions":{"#Job.Cancel":{"target":"/redfish/v1/JobService/Actions/ignored"}}
		}`),
		absent: driveVolumeReply(http.StatusNotFound, `{}`),
		a:      driveVolumeReply(http.StatusOK, aBody, aBody),
		c:      driveVolumeReply(http.StatusOK, `{"Id":"C","JobState":"VendorWaiting","JobStatus":null,"TaskState":"Completed","TaskStatus":"Critical"}`),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	jobService, err := root.JobService()
	if err != nil {
		t.Fatal(err)
	}
	items, err := jobService.Jobs()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound ||
		len(items) != 3 || items[0].ID != "B" || items[1].ID != "A" || items[2].ID != "C" {
		t.Fatalf("unexpected ordered job inventory or failed URI: %+v %v", items, err)
	}
	running, complete, unknown := items[0], items[1], items[2]
	if running.JobState != "Running" || running.JobStatus != "Warning" || running.PercentComplete == nil || *running.PercentComplete != 0 ||
		running.StartTime != "2026-01-06T10:00:00Z" || running.EndTime != "" ||
		complete.JobState != "Completed" || complete.JobStatus != "OK" || complete.PercentComplete != nil || complete.EndTime != "2026-01-06T09:05:00Z" ||
		unknown.JobState != "VendorWaiting" || unknown.JobStatus != "" || unknown.PercentComplete != nil {
		t.Fatalf("unexpected reported progress, state, health or timing: %+v", items)
	}
	direct, err := schemas.GetJob(f, a)
	if err != nil || direct == nil || direct.ID != "A" {
		t.Fatalf("unexpected direct job status: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{schemas.DefaultServiceRoot, service, jobs, next, b, absent, a, c, a}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected job, task, step, executor or action request: %v", f.calls)
	}
	var reported schemas.Job
	if err := json.Unmarshal([]byte(`{"PercentComplete":101}`), &reported); err != nil ||
		reported.PercentComplete == nil || *reported.PercentComplete != 101 || reported.JobState != "" {
		t.Fatalf("unexpected unclamped reported progress or inferred state: %+v %v", reported, err)
	}
}
