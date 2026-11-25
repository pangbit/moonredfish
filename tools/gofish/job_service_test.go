package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceRootJobSummary(t *testing.T) {
	const service = "/redfish/v1/JobService"
	const jobs = service + "/History/current"
	body := fmt.Sprintf(`{
		"Id":"job","DateTime":"2026-01-06T10:01:02+08:00","ServiceEnabled":false,"ValidationPolicy":"Manual",
		"Status":{"State":"Disabled","Health":"Warning"},"Jobs":{"@odata.id":%q},"JobDocuments":{"@odata.id":%q},
		"JobExecutors":{"@odata.id":%q},"Log":{"@odata.id":%q},
		"Actions":{"#JobService.CancelAllJobs":{"target":"/redfish/v1/JobService/Actions/ignored"}}
	}`, jobs, service+"/Documents", service+"/Executors", service+"/Log")
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"JobService":{"@odata.id":%q},"Tasks":{"@odata.id":"/redfish/v1/TaskService"}}`, service)),
		service:                    driveVolumeReply(http.StatusOK, body, body),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	label, err := root.JobService()
	if err != nil || label == nil || label.ID != "job" || label.ServiceEnabled ||
		label.DateTime != "2026-01-06T10:01:02+08:00" || label.ValidationPolicy != "Manual" ||
		label.Status.State != "Disabled" || label.Status.Health != "Warning" {
		t.Fatalf("unexpected job service summary: %+v %v", label, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, service}) {
		t.Fatalf("unexpected job, task, executor, document or action read: %v", f.calls)
	}
	direct, err := schemas.GetJobService(f, service)
	if err != nil || direct == nil || direct.ID != label.ID {
		t.Fatalf("unexpected direct job service: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, service, service}) {
		t.Fatalf("unexpected job service reads: %v", f.calls)
	}
}
