package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestEmbeddedNvmeSMARTMetrics(t *testing.T) {
	const disk = "/redfish/v1/Chassis/rack/Drives/disk0"
	const control = "/redfish/v1/Systems/node/Storage/array/Controllers/A"
	const diskMetrics, controllerMetrics = disk + "/Telemetry", control + "/Telemetry"
	const payload = `{"Id":"summary","NVMeSMART":{
	  "AvailableSparePercent":7.5,"AvailableSpareThresholdPercent":10,"PercentageUsed":112.5,
	  "CompositeTemperatureCelsius":53.25,"PowerOnHours":500.5,
	  "ControllerBusyTimeMinutes":11,"CriticalCompositeTempTimeMinutes":12,
	  "WarningCompositeTempTimeMinutes":13,"PowerCycles":14,"UnsafeShutdowns":15,
	  "DataUnitsRead":9007199254740993,"DataUnitsWritten":9223372036854775807,
	  "HostReadCommands":17,"HostWriteCommands":18,
	  "MediaAndDataIntegrityErrors":0,"NumberOfErrorInformationLogEntries":null,
	  "ThermalMgmtTemp1TotalTimeSeconds":19,"ThermalMgmtTemp1TransitionCount":20,
	  "ThermalMgmtTemp2TotalTimeSeconds":21,"ThermalMgmtTemp2TransitionCount":22,
	  "TemperatureSensorsCelsius":[55.25,null,0],"CriticalWarnings":{
	  "MediaInReadOnly":false,"OverallSubsystemDegraded":true,"PowerBackupFailed":false,
	  "SpareCapacityWornOut":true},"EGCriticalWarningSummary":{"NamespacesInReadOnlyMode":true,
	  "ReliabilityDegraded":false,"SpareCapacityUnderThreshold":true}}}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		disk:              driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Metrics":{"@odata.id":%q}}`, diskMetrics)),
		control:           driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Metrics":{"@odata.id":%q}}`, controllerMetrics)),
		diskMetrics:       driveVolumeReply(http.StatusOK, payload),
		controllerMetrics: driveVolumeReply(http.StatusOK, payload),
	}}
	drive, err := schemas.GetDrive(f, disk)
	if err != nil {
		t.Fatal(err)
	}
	driveStats, err := drive.Metrics()
	if err != nil || driveStats == nil {
		t.Fatalf("expected advertised drive metrics: %v", err)
	}
	controller, err := schemas.GetStorageController(f, control)
	if err != nil {
		t.Fatal(err)
	}
	controllerStats, err := controller.Metrics()
	if err != nil || controllerStats == nil {
		t.Fatalf("expected advertised controller metrics: %v", err)
	}
	for _, got := range []schemas.NVMeSMARTMetrics{driveStats.NVMeSMART, controllerStats.NVMeSMART} {
		for _, tc := range []struct {
			name string
			got  *float64
			want float64
		}{
			{"spare capacity", got.AvailableSparePercent, 7.5},
			{"spare threshold", got.AvailableSpareThresholdPercent, 10},
			{"reported wear", got.PercentageUsed, 112.5},
			{"composite temperature", got.CompositeTemperatureCelsius, 53.25},
			{"power on hours", got.PowerOnHours, 500.5},
		} {
			if tc.got == nil || *tc.got != tc.want {
				t.Errorf("%s: expected %g", tc.name, tc.want)
			}
		}
		for _, tc := range []struct {
			name string
			got  *int
			want int64
		}{
			{"controller busy time", got.ControllerBusyTimeMinutes, 11},
			{"critical temp time", got.CriticalCompositeTempTimeMinutes, 12},
			{"warning temp time", got.WarningCompositeTempTimeMinutes, 13},
			{"power cycles", got.PowerCycles, 14},
			{"unsafe shutdowns", got.UnsafeShutdowns, 15},
			{"data units read", got.DataUnitsRead, 9007199254740993},
			{"data units written", got.DataUnitsWritten, 9223372036854775807},
			{"host reads", got.HostReadCommands, 17},
			{"host writes", got.HostWriteCommands, 18},
			{"media integrity errors", got.MediaAndDataIntegrityErrors, 0},
			{"thermal management 1 seconds", got.ThermalMgmtTemp1TotalTimeSeconds, 19},
			{"thermal management 1 transitions", got.ThermalMgmtTemp1TransitionCount, 20},
			{"thermal management 2 seconds", got.ThermalMgmtTemp2TotalTimeSeconds, 21},
			{"thermal management 2 transitions", got.ThermalMgmtTemp2TransitionCount, 22},
		} {
			if tc.got == nil || int64(*tc.got) != tc.want {
				t.Errorf("%s: expected exact %d", tc.name, tc.want)
			}
		}
		sensors, device, group := got.TemperatureSensorsCelsius, got.CriticalWarnings, got.EGCriticalWarningSummary
		if len(sensors) != 3 || sensors[0] == nil || *sensors[0] != 55.25 || sensors[1] != nil ||
			sensors[2] == nil || *sensors[2] != 0 || got.NumberOfErrorInformationLogEntries != nil ||
			device.MediaInReadOnly || !device.OverallSubsystemDegraded || device.PowerBackupFailed ||
			!device.SpareCapacityWornOut || !group.NamespacesInReadOnlyMode ||
			group.ReliabilityDegraded || !group.SpareCapacityUnderThreshold {
			t.Fatalf("unexpected optional flags or sensors: %+v", got)
		}
	}
	if !slices.Equal(f.calls, []string{disk, diskMetrics, control, controllerMetrics}) {
		t.Fatalf("unexpected GETs: %v", f.calls)
	}
}
