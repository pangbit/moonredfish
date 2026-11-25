package main

import (
	"encoding/json"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestVolumeCapacityBytesExact(t *testing.T) {
	if strconv.IntSize != 64 {
		t.Skip("the comparison uses the 64-bit Go int contract")
	}
	cases := []struct{ body, want string }{
		{`{}`, "nil"},
		{`{"CapacityBytes":null}`, "nil"},
		{`{"CapacityBytes":0}`, "0"},
		{`{"CapacityBytes":1048576}`, "1048576"},
		{`{"CapacityBytes":9007199254740992}`, "9007199254740992"},
		{`{"CapacityBytes":9007199254740993}`, "9007199254740993"},
		{`{"CapacityBytes":9223372036854775807}`, "9223372036854775807"},
		{`{"CapacityBytes":9223372036854775808}`, "invalid"},
		{`{"CapacityBytes":1.0}`, "invalid"},
		{`{"CapacityBytes":1e3}`, "invalid"},
		{`{"CapacityBytes":"42"}`, "invalid"},
		{`{"CapacityBytes":-1}`, "-1"},
	}
	for _, tc := range cases {
		var volume schemas.Volume
		err := json.Unmarshal([]byte(tc.body), &volume)
		got := "nil"
		if err != nil {
			got = "invalid"
		} else if volume.CapacityBytes != nil {
			got = strconv.Itoa(*volume.CapacityBytes)
		}
		if got != tc.want {
			t.Errorf("%s: capacity = %s, want %s", tc.body, got, tc.want)
		}
	}
}
