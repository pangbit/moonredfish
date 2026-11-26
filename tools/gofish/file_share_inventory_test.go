package main

import (
	"encoding/json"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSavedFileShareQuota(t *testing.T) {
	max := strconv.Itoa(int(^uint(0) >> 1))
	for _, tc := range []struct {
		body string
		want string
	}{
		{`{"FileShareQuotaType":"Hard","FileShareRemainingQuotaBytes":250,"FileShareTotalQuotaBytes":1000,"RemainingCapacityPercent":37}`, `["Hard",250,1000,37]`},
		{`{"FileShareQuotaType":"Soft","FileShareTotalQuotaBytes":` + max + `}`, `["Soft",null,` + max + `,null]`},
		{`{"FileShareQuotaType":"FutureQuota","FileShareRemainingQuotaBytes":0,"FileShareTotalQuotaBytes":null}`, `["FutureQuota",0,null,null]`},
		{`{"FileShareQuotaType":null,"FileShareTotalQuotaBytes":0,"RemainingCapacityPercent":0}`, `["",null,0,0]`},
		{`{}`, `["",null,null,null]`},
	} {
		var share schemas.FileShare
		if err := json.Unmarshal([]byte(tc.body), &share); err != nil {
			t.Fatal(err)
		}
		got, err := json.Marshal([...]any{share.FileShareQuotaType, share.FileShareRemainingQuotaBytes, share.FileShareTotalQuotaBytes, share.RemainingCapacityPercent})
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != tc.want {
			t.Errorf("saved share quota: got %s, want %s", got, tc.want)
		}
	}
}

func TestSavedFileShareCapabilities(t *testing.T) {
	for _, tc := range []struct {
		body string
		want string
	}{
		{`{"FileSharingProtocols":["NFSv4_1","SMBv3_1_1",null,"FutureProtocol","NFSv4_1"],"CASupported":false,"ReplicationEnabled":true}`, `[["NFSv4_1","SMBv3_1_1","","FutureProtocol","NFSv4_1"],false,true]`},
		{`{"FileSharingProtocols":["SMBv3_0"],"CASupported":true,"ReplicationEnabled":false}`, `[["SMBv3_0"],true,false]`},
		{`{"FileSharingProtocols":[],"CASupported":null}`, `[[],false,false]`},
		{`{"FileSharingProtocols":null,"ReplicationEnabled":null}`, `[null,false,false]`},
		{`{"FileSharingProtocols":["SMBv3_1_1"]}`, `[["SMBv3_1_1"],false,false]`},
		{`{}`, `[null,false,false]`},
	} {
		var share schemas.FileShare
		if err := json.Unmarshal([]byte(tc.body), &share); err != nil {
			t.Fatal(err)
		}
		got, err := json.Marshal([...]any{share.FileSharingProtocols, share.CASupported, share.ReplicationEnabled})
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != tc.want {
			t.Errorf("saved share capability declarations: got %s, want %s", got, tc.want)
		}
	}
}

func TestSavedFileShareHealthAndThresholds(t *testing.T) {
	for _, tc := range []struct {
		body string
		want string
	}{
		{`{"Status":{"Health":"OK","HealthRollup":"Warning","State":"Enabled"},"LowSpaceWarningThresholdPercents":[50,null,0,25,50],"RemainingCapacityPercent":37}`, `["OK","Warning","Enabled",[50,null,0,25,50]]`},
		{`{"Status":{"Health":null,"State":"FutureState"}}`, `["","","FutureState",null]`},
		{`{"Status":{},"LowSpaceWarningThresholdPercents":[]}`, `["","","",[]]`},
		{`{"Status":null,"LowSpaceWarningThresholdPercents":null}`, `["","","",null]`},
		{`{"RemainingCapacityPercent":0}`, `["","","",null]`},
	} {
		var share schemas.FileShare
		if err := json.Unmarshal([]byte(tc.body), &share); err != nil {
			t.Fatal(err)
		}
		got, err := json.Marshal([...]any{share.Status.Health, share.Status.HealthRollup, share.Status.State, share.LowSpaceWarningThresholdPercents})
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != tc.want {
			t.Errorf("saved share status and thresholds: got %s, want %s", got, tc.want)
		}
	}
}
