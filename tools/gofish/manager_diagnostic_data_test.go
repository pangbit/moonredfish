package main

import (
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestManagerReportedDiagnosticSummary(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const diagnostic = manager + "/Telemetry/diagnostics"
	free := int64(9007199254740993)
	if strconv.IntSize < 64 {
		free = 512
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"demo","ManagerType":"BMC","ManagerDiagnosticData":{"@odata.id":%q},"LogServices":{"@odata.id":%q}
		}`, diagnostic, manager+"/Logs")),
		diagnostic: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"ServiceRootUptimeSeconds":3600.25,"FreeStorageSpaceKiB":%d,
			"BootTimeStatistics":{"FirmwareTimeSeconds":2.25,"InitrdTimeSeconds":null,
				"KernelTimeSeconds":0,"LoaderTimeSeconds":1.5},
			"Actions":{"#ManagerDiagnosticData.ResetMetrics":{"target":"/redfish/v1/ignored/reset"}}
		}`, diagnostic, free)),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil || owner == nil || !slices.Equal(f.calls, []string{manager}) {
		t.Fatalf("unexpected manager or implicit diagnostic read: %+v %v %v", owner, err, f.calls)
	}
	info, err := owner.ManagerDiagnosticData()
	if err != nil || info == nil || info.ODataID != diagnostic || info.ServiceRootUptimeSeconds == nil ||
		*info.ServiceRootUptimeSeconds != 3600.25 || info.FreeStorageSpaceKiB == nil || int64(*info.FreeStorageSpaceKiB) != free {
		t.Fatalf("unexpected reported uptime or storage: %+v %v", info, err)
	}
	boot := info.BootTimeStatistics
	if boot.FirmwareTimeSeconds == nil || *boot.FirmwareTimeSeconds != 2.25 || boot.InitrdTimeSeconds != nil ||
		boot.KernelTimeSeconds == nil || *boot.KernelTimeSeconds != 0 || boot.LoaderTimeSeconds == nil ||
		*boot.LoaderTimeSeconds != 1.5 || boot.UserSpaceTimeSeconds != nil ||
		!slices.Equal(f.calls, []string{manager, diagnostic}) {
		t.Fatalf("unexpected reported boot durations or extra request: %+v %v", boot, f.calls)
	}
}

func TestManagerInlineDiagnosticSummary(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const diagnostic = manager + "/Telemetry/diagnostics"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"ManagerDiagnosticData":{"@odata.id":%q,"Id":"expanded","ServiceRootUptimeSeconds":0}
		}`, diagnostic)),
		diagnostic: driveVolumeReply(http.StatusOK, `{"ServiceRootUptimeSeconds":45.5}`),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil {
		t.Fatal(err)
	}
	first, err := owner.ManagerDiagnosticData()
	if err != nil || first == nil || first.ServiceRootUptimeSeconds == nil || *first.ServiceRootUptimeSeconds != 0 ||
		!slices.Equal(f.calls, []string{manager}) {
		t.Fatalf("unexpected expanded observation: %+v %v %v", first, err, f.calls)
	}
	next, err := owner.ManagerDiagnosticData()
	if err != nil || next == nil || next.ServiceRootUptimeSeconds == nil || *next.ServiceRootUptimeSeconds != 45.5 ||
		!slices.Equal(f.calls, []string{manager, diagnostic}) {
		t.Fatalf("unexpected linked observation: %+v %v %v", next, err, f.calls)
	}
}
