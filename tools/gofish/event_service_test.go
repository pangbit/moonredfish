package main

import (
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceRootEventCapabilities(t *testing.T) {
	const service = "/redfish/v1/EventService"
	const stream = service + "/Events"
	body := fmt.Sprintf(`{
		"Id":"event","ServiceEnabled":false,"DeliveryRetryAttempts":0,"DeliveryRetryIntervalSeconds":15,
		"EventFormatTypes":["Event",null,"MetricReport","VendorFormat"],
		"RegistryPrefixes":["Base","",null,"DemoOps"],"ResourceTypes":["#Sensor.v1_0_0.Sensor","Chassis"],
		"ServerSentEventUri":%q,"Status":{"State":"Disabled","Health":"Warning"},
		"Subscriptions":{"@odata.id":%q},
		"Actions":{"#EventService.SubmitTestEvent":{"target":"/redfish/v1/EventService/Actions/ignored"}}
	}`, stream, service+"/Subscriptions")
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"EventService":{"@odata.id":%q}}`, service)),
		service:                    driveVolumeReply(http.StatusOK, body, body),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	label, err := root.EventService()
	if err != nil || label == nil || label.ID != "event" || label.ServiceEnabled ||
		label.DeliveryRetryAttempts != 0 || label.DeliveryRetryIntervalSeconds != 15 ||
		!slices.Equal(label.EventFormatTypes, []schemas.EventFormatType{"Event", "", "MetricReport", "VendorFormat"}) ||
		!slices.Equal(label.RegistryPrefixes, []string{"Base", "", "", "DemoOps"}) ||
		!slices.Equal(label.ResourceTypes, []string{"#Sensor.v1_0_0.Sensor", "Chassis"}) ||
		label.ServerSentEventURI != stream || label.Status.State != "Disabled" || label.Status.Health != "Warning" {
		t.Fatalf("unexpected reported event summary: %+v %v", label, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, service}) {
		t.Fatalf("unexpected stream, subscription or action read: %v", f.calls)
	}
	direct, err := schemas.GetEventService(f, service)
	if err != nil || direct == nil || direct.ID != label.ID {
		t.Fatalf("unexpected direct event service: %+v %v", direct, err)
	}
	if !slices.Equal(f.calls, []string{schemas.DefaultServiceRoot, service, service}) {
		t.Fatalf("unexpected event service reads: %v", f.calls)
	}
}
