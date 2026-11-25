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

func TestManagerReportedMemoryAndECCSummary(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const diagnostic = manager + "/Telemetry/diagnostics"
	total, available := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		total, available = 1025, 1024
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"ManagerDiagnosticData":{"@odata.id":%q},"Links":{"ManagerForServers":[{"@odata.id":"/redfish/v1/Systems/node"}]}
		}`, diagnostic)),
		diagnostic: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"FreeStorageSpaceKiB":512,
			"MemoryStatistics":{"TotalBytes":%d,"AvailableBytes":%d,"FreeBytes":0,"UsedBytes":null,"BuffersAndCacheBytes":128},
			"MemoryECCStatistics":{"CorrectableECCErrorCount":3,"UncorrectableECCErrorCount":0}
		}`, total, available)),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil {
		t.Fatal(err)
	}
	result, err := owner.ManagerDiagnosticData()
	if err != nil || result == nil || result.FreeStorageSpaceKiB == nil || *result.FreeStorageSpaceKiB != 512 {
		t.Fatalf("unexpected requested manager diagnostics: %+v %v", result, err)
	}
	mem, ecc := result.MemoryStatistics, result.MemoryECCStatistics
	for _, v := range []struct {
		actual *int
		want   int64
	}{
		{mem.TotalBytes, total}, {mem.AvailableBytes, available}, {mem.FreeBytes, 0},
		{mem.BuffersAndCacheBytes, 128}, {ecc.CorrectableECCErrorCount, 3}, {ecc.UncorrectableECCErrorCount, 0},
	} {
		if v.actual == nil || int64(*v.actual) != v.want {
			t.Fatalf("unexpected independent manager memory or ECC counter: %+v %+v", mem, ecc)
		}
	}
	if mem.UsedBytes != nil || mem.SharedBytes != nil || !slices.Equal(f.calls, []string{manager, diagnostic}) {
		t.Fatalf("unexpected computed memory, host call, or field presence: %+v %v", mem, f.calls)
	}
}

func TestManagerReportedProcessorAndBusSummary(t *testing.T) {
	const manager = "/redfish/v1/Managers/demo"
	const diagnostic = manager + "/Telemetry/diagnostics"
	first, second := int64(9007199254740993), int64(9007199254740992)
	if strconv.IntSize < 64 {
		first, second = 33, 32
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		manager: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"ManagerDiagnosticData":{"@odata.id":%q}}`, diagnostic)),
		diagnostic: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"ProcessorStatistics":{"KernelPercent":0,"UserPercent":12.5},"I2CBuses":[
				{"I2CBusName":"shared-label","BusErrorCount":0,"NACKCount":null,"TotalTransactionCount":%d},
				{"I2CBusName":"shared-label","NACKCount":3,"TotalTransactionCount":%d}]
		}`, first, second)),
	}}
	owner, err := schemas.GetManager(f, manager)
	if err != nil {
		t.Fatal(err)
	}
	value, err := owner.ManagerDiagnosticData()
	if err != nil || value == nil || len(value.I2CBuses) != 2 {
		t.Fatalf("expected reported manager CPU and bus telemetry: %+v %v", value, err)
	}
	cpu := value.ProcessorStatistics
	if cpu.KernelPercent == nil || *cpu.KernelPercent != 0 || cpu.UserPercent == nil || *cpu.UserPercent != 12.5 {
		t.Fatalf("unexpected reported CPU proportions: %+v", cpu)
	}
	a, b := value.I2CBuses[0], value.I2CBuses[1]
	if a.I2CBusName != "shared-label" || b.I2CBusName != a.I2CBusName ||
		a.BusErrorCount == nil || *a.BusErrorCount != 0 || a.NACKCount != nil ||
		a.TotalTransactionCount == nil || int64(*a.TotalTransactionCount) != first ||
		b.BusErrorCount != nil || b.NACKCount == nil || *b.NACKCount != 3 ||
		b.TotalTransactionCount == nil || int64(*b.TotalTransactionCount) != second ||
		!slices.Equal(f.calls, []string{manager, diagnostic}) {
		t.Fatalf("unexpected bus order, counters/presence, or extra request: %+v %+v %v", a, b, f.calls)
	}
}
