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
