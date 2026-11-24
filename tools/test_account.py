#!/usr/bin/env python3
"""Account/role metadata and explicit GET-only links; no access decisions or account controls."""
import argparse
from collections import Counter
import copy
import hashlib
import json
import platform
import subprocess
import tempfile
from pathlib import Path

from test_gofish import ENV, REPO, ROOT, fixture, run_adapter
from test_parity import MISSING, NULL, NIL, error, ok, value, trace_cases
from test_certificate import FULL as CERTIFICATE, project as certificate_project

PREFIX = ROOT + "/AccountTests"
CLIENTS = ("moonredfish", "gofish")
ACCOUNT_STRINGS = ("AccountExpiration","EmailAddress","OneTimePasscodeDeliveryAddress","PasswordExpiration","PhoneNumber","RoleId","UserName")
ACCOUNT_BOOLS = ("Enabled","HostBootstrapAccount","Locked","PasswordChangeRequired","SecretKeySet","StrictAccountTypes")
ACCOUNT_ARRAYS = ("AccountTypes","OEMAccountTypes")
ROLE_STRINGS = ("AlternateRoleId","RoleId")
ROLE_BOOLS = ("IsPredefined","Restricted")
ROLE_ARRAYS = ("AssignedPrivileges","OemPrivileges")
ACCOUNT = {"AccountExpiration":"2030-01-01T00:00:00Z","EmailAddress":"synthetic@example.invalid","OneTimePasscodeDeliveryAddress":"synthetic-otp@example.invalid","PasswordExpiration":"future-format","PhoneNumber":"synthetic-phone","RoleId":"ReportedRole","UserName":"synthetic-user",
           "Enabled":True,"HostBootstrapAccount":False,"Locked":True,"PasswordChangeRequired":True,"SecretKeySet":False,"StrictAccountTypes":False,
           "AccountTypes":["Redfish","OEM","Redfish"],"OEMAccountTypes":["SyntheticType"],"MFABypass":{"BypassTypes":["FutureBypass"]},
           "Actions":{"#ManagerAccount.ChangePassword":{"target":ROOT+"/MustNotChangePassword"},"#ManagerAccount.GenerateSecretKey":{"target":ROOT+"/MustNotGenerateSecret"}}}
ROLE = {"AlternateRoleId":"DoNotFollowAlternate","RoleId":"ReportedRoleId","IsPredefined":False,"Restricted":True,"AssignedPrivileges":["Login","ConfigureComponents","Login"],"OemPrivileges":["SyntheticPrivilege"]}


def field(raw,key,default,client):
    if raw.get(key) is None:
        return NIL if default is None else value(default)
    return value(["" if item is None else item for item in raw[key]]) if default is None else value(raw[key])


def project(raw,client,kind="account"):
    if kind=="resource":return {"uri":raw["@odata.id"],"id":raw["Id"],"name":raw["Name"]}
    strings,bools,arrays=(ACCOUNT_STRINGS,ACCOUNT_BOOLS,ACCOUNT_ARRAYS) if kind=="account" else (ROLE_STRINGS,ROLE_BOOLS,ROLE_ARRAYS)
    fields={**{k:field(raw,k,"",client) for k in strings},**{k:field(raw,k,False,client) for k in bools},**{k:field(raw,k,None,client) for k in arrays}}
    if kind=="account":
        bypass=raw.get("MFABypass")
        fields["MFABypass"]={"BypassTypes":field(bypass if isinstance(bypass,dict) else {},"BypassTypes",None,client)}
    return {"uri":raw["@odata.id"],"id":raw["Id"],"fields":fields}


def make_cases():
    cases,routes=[],{ROOT+"/":{"Id":"RootService"}}
    def resource(uri,body):return {"@odata.id":uri,"Id":uri.rsplit("/",1)[-1],"Name":"Synthetic resource",**copy.deepcopy(body)}
    def link(uri):return {"@odata.id":uri}
    def add(ident,kind,body,expected=None,gets=None,reject=False):
        uri=PREFIX+"/Cases/"+ident;raw=resource(uri,body);routes[uri]=raw
        if reject:expected={"moonredfish":error("invalid_response"),"gofish":error("json_type")}
        elif expected is None:expected={c:ok(project(raw,c,kind)) for c in CLIENTS}
        cases.append({"id":ident,"kind":kind,"uri":uri,"input":raw,"expected":expected,"gets":{c:[uri,*(gets or {}).get(c,[])] for c in CLIENTS}})
    for kind,full,fields in (("account",ACCOUNT,(*ACCOUNT_STRINGS,*ACCOUNT_BOOLS,*ACCOUNT_ARRAYS)),("role",ROLE,(*ROLE_STRINGS,*ROLE_BOOLS,*ROLE_ARRAYS))):
        add(kind+"_full",kind,full)
        add(kind+"_missing",kind,{})
        add(kind+"_null",kind,{k:None for k in fields})
    add("account_empty_lists","account",{**ACCOUNT,"AccountTypes":[],"OEMAccountTypes":[]})
    add("role_empty_privileges","role",{**ROLE,"AssignedPrivileges":[],"OemPrivileges":[]})
    add("future_account_types","account",{**ACCOUNT,"AccountTypes":["FutureType"],"OEMAccountTypes":["FutureOEM"]})
    add("future_privileges","role",{**ROLE,"AssignedPrivileges":["FuturePrivilege"],"OemPrivileges":["FutureOEM"]})
    add("expired_report_not_applied","account",{**ACCOUNT,"AccountExpiration":"2000-01-01T00:00:00Z"})
    for ident,kind,body in (("enabled_wrong_type","account",{**ACCOUNT,"Enabled":"false"}),("restricted_wrong_type","role",{**ROLE,"Restricted":1}),("account_types_wrong_type","account",{**ACCOUNT,"AccountTypes":"Redfish"})):
        add(ident,kind,body,reject=True)
    for ident,kind,full,key in (("account_null_member","account",ACCOUNT,"AccountTypes"),("role_null_member","role",ROLE,"AssignedPrivileges")):
        add(ident,kind,{**full,key:[None]})
    add("unselected_mfa_wrong_type","account",{**ACCOUNT,"MFABypass":"wrong-type"},reject=True)
    add("mfa_null","account",{**ACCOUNT,"MFABypass":None})
    add("mfa_null_member","account",{**ACCOUNT,"MFABypass":{"BypassTypes":[None,"FutureBypass"]}})
    add("mfa_bypass_wrong_type","account",{**ACCOUNT,"MFABypass":{"BypassTypes":True}},reject=True)
    service,a0,a1,r0,r1,cert=(PREFIX+"/Objects/"+n for n in ("Service","A0","A1","R0","R1","Certificate"))
    ap,ap2,rp,rp2,cp=(PREFIX+"/Pages/"+n for n in ("Accounts","Accounts?$skip=1","Roles","Roles?$skip=1","Certificates"))
    for uri,body in ((service,{"Accounts":link(ap),"Roles":link(rp)}),(a0,{**ACCOUNT,"Links":{"Role":link(r0)},"Certificates":link(cp)}),(a1,{**ACCOUNT,"UserName":"synthetic-other"}),(r0,ROLE),(r1,{**ROLE,"RoleId":"AnotherReportedRole"}),(cert,CERTIFICATE)):
        routes[uri]=resource(uri,body)
    for page,member,next_page in ((ap,a1,ap2),(ap2,a0,None),(rp,r1,rp2),(rp2,r0,None),(cp,cert,None)):
        routes[page]={"Members":[link(member)]}
        if next_page:routes[page]["Members@odata.nextLink"]=next_page
    def items(uris,client,kind):return value([project(routes[u],client,kind) for u in uris])
    add("service_link","service",{"AccountService":link(service)},{c:ok(value(project(routes[service],c,"resource"))) for c in CLIENTS},{c:[service] for c in CLIENTS})
    inline_service={**routes[service],"Name":"Inline service"}
    add("service_inline_differs","service",{"AccountService":inline_service},{c:ok(value(project(inline_service,c,"resource"))) for c in CLIENTS},{c:[] for c in CLIENTS})
    for kind,key,page,page2,members,model in (("accounts","Accounts",ap,ap2,[a1,a0],"account"),("roles","Roles",rp,rp2,[r1,r0],"role")):
        add(kind+"_paged",kind,{key:link(page)},{c:ok(items(members,c,model)) for c in CLIENTS},{c:[page,page2,*members] for c in CLIENTS})
    add("role_link_not_role_id","account_role",ACCOUNT|{"Links":{"Role":link(r0)}},{c:ok(value(project(routes[r0],c,"role"))) for c in CLIENTS},{c:[r0] for c in CLIENTS})
    add("role_inline_still_gets","account_role",ACCOUNT|{"Links":{"Role":{**routes[r0],"RoleId":"InlineDifferentRole"}}},{c:ok(value(project(routes[r0],c,"role"))) for c in CLIENTS},{c:[r0] for c in CLIENTS})
    add("account_certificates","certificates",ACCOUNT|{"Certificates":link(cp)},{c:ok(value([certificate_project(routes[cert],c)])) for c in CLIENTS},{c:[cp,cert] for c in CLIENTS})
    for ident,kind,body,native in (("service_absent","service",{},MISSING),("roles_null","roles",{"Roles":None},NULL),("role_link_absent","account_role",ACCOUNT,MISSING)):
        add(ident,kind,body,{"moonredfish":ok(NIL),"gofish":ok(NIL)})
    empty=PREFIX+"/Pages/Empty";routes[empty]={"Members":[]}
    add("accounts_empty","accounts",{"Accounts":link(empty)},{c:ok(NIL) for c in CLIENTS},{c:[empty] for c in CLIENTS})
    duplicate=PREFIX+"/Pages/Duplicate";routes[duplicate]={"Members":[link(a0),link(a0)]}
    add("accounts_duplicates","accounts",{"Accounts":link(duplicate)},{c:ok(items([a0,a0],c,"account")) for c in CLIENTS},{c:[duplicate,a0,a0] for c in CLIENTS})
    denied,partial=PREFIX+"/Denied",PREFIX+"/Pages/Partial";routes[denied]=(403,{});routes[partial]={"Members":[link(a0),link(denied)]}
    add("accounts_partial_failure","accounts",{"Accounts":link(partial)},{c:error("collection",items([a0],c,"account")) for c in CLIENTS},{c:[partial,a0,denied] for c in CLIENTS})
    routes["/outside"]=resource("/outside",ROLE)
    add("unsafe_role_link","account_role",ACCOUNT|{"Links":{"Role":link("/outside")}},{"moonredfish":error("invalid_path"),"gofish":ok(value(project(routes["/outside"],"gofish","role")))},{"moonredfish":[],"gofish":["/outside"]})
    routes[PREFIX]={"Cases":[{"ID":c["id"],"URI":c["uri"],"Kind":c["kind"]} for c in cases]}
    return cases,routes


def item_ids(kind):
    if kind in ("account","role"):
        typ="ManagerAccount" if kind=="account" else "Role"
        fields=(*ACCOUNT_STRINGS,*ACCOUNT_BOOLS,*ACCOUNT_ARRAYS) if kind=="account" else (*ROLE_STRINGS,*ROLE_BOOLS,*ROLE_ARRAYS)
        extra=["schemas::field::ManagerAccount.MFABypass","schemas::type::MFABypass","schemas::field::MFABypass.BypassTypes"] if kind=="account" else []
        return ["schemas::type::"+typ,"schemas::method::*"+typ+".UnmarshalJSON"]+["schemas::field::"+typ+"."+k.replace("RoleId","RoleID") for k in fields]+extra
    return {"service":[".::method::*Service.AccountService"],"accounts":["schemas::method::*AccountService.Accounts"],"roles":["schemas::method::*AccountService.Roles"],"account_role":["schemas::method::*ManagerAccount.Role"],"certificates":["schemas::method::*ManagerAccount.Certificates"]}[kind]


def main():
    parser = argparse.ArgumentParser(description=__doc__); parser.add_argument("--report", type=Path); args = parser.parse_args()
    cases, routes = make_cases(); observed = {}
    with tempfile.TemporaryDirectory(prefix="moonredfish-account-") as tmp:
        binary = Path(tmp) / "gofish-compare"
        subprocess.run(["go", "build", "-mod=readonly", "-o", str(binary), "."], cwd=REPO / "tools/gofish", env=ENV, check=True, timeout=180)
        for client, command in {"moonredfish": ["moon", "run", "examples/compare", "--target", "native", "--"], "gofish": [str(binary)]}.items():
            with fixture(routes) as (endpoint, state):
                output = run_adapter(client, command, "account", endpoint)["cases"]; traces = trace_cases(state["requests"], cases)
                assert set(output) == {c["id"] for c in cases}
                for case in cases:
                    ident = case["id"]
                    assert output[ident] == case["expected"][client], f"{client}: {ident}: {output[ident]!r} != {case['expected'][client]!r}"
                    assert Counter(traces[ident]) == Counter(case["gets"][client]), f"{client}: {ident} requests differ: {traces[ident]}"
                assert traces["startup"] == ([ROOT + "/"] if client == "gofish" else []) + [PREFIX]
                assert not state["unexpected"] and state["login"] == state["logout"] == 0
                observed[client] = {"observations": output, "request_sequences": traces}
            print(client + ": account/role metadata and explicit links checked without auth changes, secret operations or access decisions")
    matrix = json.loads((REPO / "docs/gofish/api-v0.27.0.json").read_text())
    ids = {f["package"] + "::" + r["kind"] + "::" + r["name"] for f in matrix["files"] for r in f["symbols"]}
    for case in cases:
        case["item_ids"] = item_ids(case["kind"]); assert set(case["item_ids"]) <= ids
        m, g = case["expected"]["moonredfish"], case["expected"]["gofish"]
        case["relation"] = "same_selected_observation" if m == g else "both_reject" if not m["ok"] and not g["ok"] and m["value"] == g["value"] else "known_difference"
    paths = ("model_decode.mbt", "account_inventory.mbt", "account_links.mbt", "tools/test_account.py", "tools/gofish/account.go", "examples/compare/account.mbt", "certificate_inventory.mbt", "certificate_links.mbt", "inventory_fields.mbt", "inventory_links.mbt", "moonredfish.mbt",
             "examples/compare/certificate.mbt", "examples/compare/pcie.mbt", "examples/compare/main.mbt", "tools/gofish/certificate.go",
             "examples/compare/boot.mbt", "examples/compare/task.mbt", "tools/gofish/task.go", "tools/gofish/boot.go", "tools/gofish/pcie.go", "tools/gofish/main.go", "tools/test_certificate.py", "tools/test_gofish.py", "tools/test_parity.py")
    report = {"reference": matrix["reference"], "subject_base_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=REPO, text=True).strip(),
              "environment": {"os": platform.system(), "arch": platform.machine(), "go": subprocess.check_output(["go", "version"], text=True).strip(), "moon": subprocess.check_output(["moon", "version", "--all"], env=ENV, text=True).strip()},
              "scope": "GoFish-aligned account/role scalar defaults, nil/string slices and MFABypass decoding; generic AccountService and collection/link gaps remain. No global mode, control operation, exception decision or physical BMC.",
              "summary": dict(Counter(c["relation"] for c in cases)), "cases": [{k: v for k, v in c.items() if k != "expected"} for c in cases], "adapters": observed,
              "fixtures_sha256": {u: hashlib.sha256(json.dumps(b).encode()).hexdigest() for u, b in routes.items()},
              "source_sha256": {n: hashlib.sha256((REPO / n).read_bytes()).hexdigest() for n in paths}}
    if args.report:
        args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    print(f"{len(cases)} account/role cases; {report['summary']}; no complete account/role/GoFish equivalence claim")


if __name__ == "__main__":
    main()
