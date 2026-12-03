"""Windows helper regressions: real PowerShell/CIM, simulated policy providers.

These tests never create a firewall rule and do not claim offline qualification.
The actual helper's hash, active-policy validation, rollback and cleanup execute.
Firewall cmdlets and the read-only COM mask getter are simulated.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import sh28_offline as offline
from verify_sh28_workbench_copyalone import require_offline_pass

MOCKS = r"""
param([string]$Operation,[string]$RequestPath,[string]$ResponsePath)
$ErrorActionPreference='Stop'
# Import metadata/formatters only, before shadowing firewall commands. No
# provider query or policy action. Returned rules are real client CIM instances.
Import-Module NetSecurity -ErrorAction Stop
$global:offlineTestState='STATE'
$global:offlineTestFault='FAULT'
$global:offlineTestProgram=(Get-Content -Raw -LiteralPath $RequestPath | ConvertFrom-Json).program
$global:offlineTestActiveQueries=0
$global:offlineTestMaskReads=0
function New-Object {
    [CmdletBinding()]param([string]$ComObject)
    if ($ComObject -ne 'HNetCfg.FwPolicy2') {throw 'Unexpected COM object in test'}
    $global:offlineTestMaskReads+=1
    $mask=[int]4
    if ($global:offlineTestFault -eq 'mask-zero') {$mask=[int]0}
    if ($global:offlineTestFault -eq 'mask-eight') {$mask=[int]8}
    if ($global:offlineTestFault -eq 'mask-negative') {$mask=[int]-1}
    if ($global:offlineTestFault -eq 'mask-huge') {$mask=[int]0x7fffffff}
    if ($global:offlineTestFault -eq 'mask-array') {$mask=[int[]]@(4)}
    if ($global:offlineTestFault -eq 'mask-bool') {$mask=$true}
    if ($global:offlineTestFault -eq 'mask-float') {$mask=[double]4}
    if ($global:offlineTestFault -eq 'mask-string') {$mask='4'}
    if ($global:offlineTestFault -eq 'mask-null') {$mask=$null}
    if ($global:offlineTestFault -eq 'all-active-inactive' -or $global:offlineTestFault -eq 'all-active-full') {$mask=[int]7}
    if ($global:offlineTestFault -eq 'multi-active') {$mask=[int]3}
    if ($global:offlineTestFault -eq 'mask-change' -and $global:offlineTestMaskReads -ge 3) {$mask=[int]7}
    $policy=[pscustomobject]@{CurrentProfileTypes=$mask}
    $policy | Add-Member -MemberType ScriptMethod -Name FirewallEnabled -Value {
        param($bit)
        if ($global:offlineTestFault -eq 'com-disabled') {return $false}
        if ($global:offlineTestFault -eq 'com-enabled-integer') {return [int]1}
        return $true
    }
    $policy | Add-Member -MemberType ScriptMethod -Name ExcludedInterfaces -Value {
        param($bit)
        if ($global:offlineTestFault -eq 'excluded-interface') {return 'Ethernet'}
        if ($global:offlineTestFault -eq 'unknown-exclusion') {return [int]1}
        if ($global:offlineTestFault -eq 'empty-exclusion') {return ''}
        return $null
    }
    return $policy
}
function Get-FileHash { throw 'Get-FileHash MUST NOT be called by the helper' }
function Get-NetFirewallRule {
    [CmdletBinding()]param([string]$PolicyStore,[string]$Name)
    if (![IO.File]::Exists($global:offlineTestState)) {
        if (!($global:offlineTestFault -eq 'active-stuck' -and $PolicyStore -eq 'ActiveStore' -and
              [IO.File]::Exists($global:offlineTestState+'.created'))) { return }
    }
    if ($PolicyStore -eq 'ActiveStore') {$global:offlineTestActiveQueries+=1}
    $enforcement=[uint16[]]@(1,1,1);$enforcementType=[Microsoft.Management.Infrastructure.CimType]::UInt16Array
    if ($global:offlineTestFault -eq 'single-full') {$enforcement=[uint16[]]@(1)}
    if ($global:offlineTestFault -eq 'double-full') {$enforcement=[uint16[]]@(1,1)}
    if ($global:offlineTestFault -eq 'unenforced') {$enforcement=[uint16[]]@(1,16)}
    if ($global:offlineTestFault -eq 'mixed-disabled') {$enforcement=[uint16[]]@(1,2)}
    if ($global:offlineTestFault -eq 'unknown-status') {$enforcement=[uint16[]]@(65535)}
    if ($global:offlineTestFault -eq 'empty-status') {$enforcement=[uint16[]]@()}
    if ($global:offlineTestFault -eq 'delayed-full' -and $PolicyStore -eq 'ActiveStore' -and $global:offlineTestActiveQueries -lt 3) {return}
    if ($global:offlineTestFault -in @('inactive-profile','all-active-inactive','mask-change','multi-active')) {$enforcement=[uint16[]]@(5,1)}
    if ($global:offlineTestFault -eq 'all-inactive') {$enforcement=[uint16[]]@(5,5)}
    if ($global:offlineTestFault -eq 'mixed-zero') {$enforcement=[uint16[]]@(1,0)}
    if ($global:offlineTestFault -eq 'zero-status') {$enforcement=[uint16[]]@(0)}
    if ($PolicyStore -eq 'PersistentStore') {$enforcement=[uint16[]]@(0)}
    if ($global:offlineTestFault -eq 'boolean-status') {
        $enforcement=[bool[]]@($true);$enforcementType=[Microsoft.Management.Infrastructure.CimType]::BooleanArray
    }
    if ($global:offlineTestFault -eq 'float-status') {
        $enforcement=[double[]]@(1);$enforcementType=[Microsoft.Management.Infrastructure.CimType]::Real64Array
    }
    $action=[uint16]4;if ($global:offlineTestFault -eq 'wrong-action') {$action=[uint16]2}
    $rule=[Microsoft.Management.Infrastructure.CimInstance]::new('MSFT_NetFirewallRule','root/standardcimv2')
    foreach ($pair in @{Name=$Name;InstanceID=$Name;Status='Simulated test rule';PolicyStoreSource=$PolicyStore}.GetEnumerator()) {
        $rule.CimInstanceProperties.Add([Microsoft.Management.Infrastructure.CimProperty]::Create(
            $pair.Key,$pair.Value,[Microsoft.Management.Infrastructure.CimType]::String,[Microsoft.Management.Infrastructure.CimFlags]::None))
    }
    foreach ($pair in @{Direction=[uint16]2;Action=$action;Enabled=[uint16]1;Profiles=[uint16]0;
                       PrimaryStatus=[uint16]1;PolicyStoreSourceType=[uint16]1}.GetEnumerator()) {
        $type=[Microsoft.Management.Infrastructure.CimType]::UInt16;$value=$pair.Value
        if ($pair.Key -eq 'Direction') {
            if ($global:offlineTestFault -eq 'array-direction') {$value=[uint16[]]@(2);$type=[Microsoft.Management.Infrastructure.CimType]::UInt16Array}
            if ($global:offlineTestFault -eq 'boolean-direction') {$value=$true;$type=[Microsoft.Management.Infrastructure.CimType]::Boolean}
        }
        $rule.CimInstanceProperties.Add([Microsoft.Management.Infrastructure.CimProperty]::Create(
            $pair.Key,$value,$type,[Microsoft.Management.Infrastructure.CimFlags]::None))
    }
    $rule.CimInstanceProperties.Add([Microsoft.Management.Infrastructure.CimProperty]::Create(
        'StatusCode',[uint32]65536,[Microsoft.Management.Infrastructure.CimType]::UInt32,[Microsoft.Management.Infrastructure.CimFlags]::None))
    $rule.CimInstanceProperties.Add([Microsoft.Management.Infrastructure.CimProperty]::Create(
        'EnforcementStatus',$enforcement,$enforcementType,[Microsoft.Management.Infrastructure.CimFlags]::None))
    return $rule
}
function Get-NetFirewallApplicationFilter {
    [CmdletBinding()]param($AssociatedNetFirewallRule)
    $value=$global:offlineTestProgram
    if ($global:offlineTestFault -eq 'wrong-program') {$value=$value+'.other'}
    [pscustomobject]@{Program=$value}
}
function New-NetFirewallRule {
    [CmdletBinding()]param($PolicyStore,$Name,$DisplayName,$Description,$Direction,$Action,$Enabled,$Profile,$Program,$Protocol)
    [IO.File]::WriteAllText($global:offlineTestState,[string]$Program)
    [IO.File]::WriteAllText($global:offlineTestState+'.created','created')
}
function Remove-NetFirewallRule {
    [CmdletBinding()]param($PolicyStore,$Name)
    [IO.File]::Delete($global:offlineTestState)
    [IO.File]::WriteAllText($global:offlineTestState+'.removed','removed')
}
function Get-Service {
    [CmdletBinding()]param($Name)
    [pscustomobject]@{Status='Running'}
}
function Get-NetFirewallProfile {
    [CmdletBinding()]param($PolicyStore)
    foreach ($name in @('Domain','Private','Public')) {
        $enabled=[uint16]1
        if ($global:offlineTestFault -eq 'disabled-profile' -and $name -eq 'Public') {$enabled=[uint16]0}
        if ($global:offlineTestFault -eq 'unconfigured-profile' -and $name -eq 'Public') {$enabled=[uint16]2}
        $merge=[uint16]1
        if ($global:offlineTestFault -eq 'local-merge-disabled' -and $name -eq 'Public') {$merge=[uint16]0}
        if ($global:offlineTestFault -eq 'duplicate-profile' -and $name -eq 'Public') {$name='Private'}
        [pscustomobject]@{Name=$name;Enabled=$enabled;AllowLocalFirewallRules=$merge;DisabledInterfaceAliases=[string[]]@()}
    }
}
& 'HELPER' -Operation $Operation -RequestPath $RequestPath -ResponsePath $ResponsePath
exit $LASTEXITCODE
"""


@unittest.skipUnless(os.name == "nt", "Windows PowerShell helper")
class OfflineHelperTests(unittest.TestCase):
    def fixture(self, root, fault=""):
        copied=root/"copy 世界"/"openc.exe";copied.parent.mkdir()
        copied.write_bytes(bytes(range(256))*257)
        wrapper=root/"mock-firewall.ps1";state=root/"simulated-rule"
        def quote(value):
            return str(value).replace("'","''")
        wrapper.write_text(MOCKS.replace("STATE",quote(state)).replace("FAULT",fault)
                           .replace("HELPER",quote(offline.HELPER.resolve())),encoding="utf-8-sig")
        return copied,wrapper,state

    def test_complete_helper_cycle_hashes_without_cmdlet_and_keeps_parent_environment(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);copied,wrapper,state=self.fixture(root)
            parent_path=os.environ.get("PSModulePath")
            with patch.object(offline,"HELPER",wrapper):
                with offline.offline_copied_executable(copied,root/"evidence") as record:
                    self.assertTrue(state.exists())
            self.assertEqual(os.environ.get("PSModulePath"),parent_path)
            self.assertEqual(record["status"],"PASS")
            self.assertEqual(record["sha256"],hashlib.sha256(copied.read_bytes()).hexdigest())
            require_offline_pass(record,copied,record["sha256"])
            self.assertTrue(record["remove"]["response"]["rule_absent_from_active_and_persistent_stores"])
            self.assertFalse(state.exists())
            self.assertTrue(Path(str(state)+".removed").exists())
            self.assertEqual(record["create"]["module_path"],
                             str(Path(os.environ["SystemRoot"])/"System32/WindowsPowerShell/v1.0/Modules"))
            raw=record["create"]["response"]["evidence"]["active_rule"]["enforcement_status_raw"]
            self.assertEqual(raw["type"],"System.UInt16[]")
            self.assertEqual([x["value"] for x in raw["values"]],[1,1,1])
            self.assertTrue(all(x["type"]=="System.UInt16" for x in raw["values"]))
            self.assertEqual(raw["cim_type"],"UInt16Array")
            self.assertEqual(raw["source"],"CimInstanceProperties")
            self.assertEqual([x["text"] for x in raw["adapter"]["values"]],["Enforced"]*3)

    def test_changed_binary_during_workload_still_fails_and_cleans_up(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);copied,wrapper,state=self.fixture(root)
            with patch.object(offline,"HELPER",wrapper),self.assertRaisesRegex(RuntimeError,"Copied executable changed"):
                with offline.offline_copied_executable(copied,root/"evidence"):
                    copied.write_bytes(b"replaced after setup")
            record=json.loads((root/"evidence/report.json").read_text())
            self.assertEqual(record["status"],"FAIL")
            self.assertTrue(record["cleanup_verified"])
            self.assertFalse(state.exists())

    def test_bad_initial_hash_prevents_rule_creation(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);copied,wrapper,state=self.fixture(root)
            evidence=root/"evidence";evidence.mkdir();request=evidence/"request.json"
            request.write_text(json.dumps({"rule_name":"OpenC-SH28-Offline-"+"a"*32,
                "program":str(copied),"owned_directory":str(copied.parent),"sha256":"0"*64}))
            with patch.object(offline,"HELPER",wrapper),self.assertRaisesRegex(RuntimeError,"identity differs"):
                offline._operation("create",request,evidence)
            self.assertFalse(Path(str(state)+".created").exists())

    def test_unenforced_rule_and_disabled_profile_are_rejected_and_rolled_back(self):
        for fault,error in (("unenforced","not fully enforced"),("disabled-profile","profiles must all")):
            with self.subTest(fault=fault),tempfile.TemporaryDirectory() as temporary:
                root=Path(temporary);copied,wrapper,state=self.fixture(root,fault)
                launched=False
                with patch.object(offline,"HELPER",wrapper),self.assertRaisesRegex(RuntimeError,error):
                    with offline.offline_copied_executable(copied,root/"evidence"):
                        launched=True
                self.assertFalse(launched)
                record=json.loads((root/"evidence/report.json").read_text())
                self.assertEqual(record["status"],"FAIL")
                self.assertFalse(record["network_isolation_asserted"])
                self.assertTrue(record["cleanup_verified"])
                self.assertFalse(state.exists())

    def test_wrong_program_filter_cannot_be_accepted_or_removed(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);copied,wrapper,state=self.fixture(root,"wrong-program")
            with patch.object(offline,"HELPER",wrapper),self.assertRaisesRegex(RuntimeError,"exact executable path"):
                with offline.offline_copied_executable(copied,root/"evidence"):
                    self.fail("workload launched under wrong program rule")
            record=json.loads((root/"evidence/report.json").read_text())
            self.assertEqual(record["status"],"FAIL")
            self.assertFalse(record["cleanup_verified"])
            self.assertFalse(Path(str(state)+".removed").exists())

    def test_active_store_residue_cannot_pass_cleanup(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);copied,wrapper,state=self.fixture(root,"active-stuck")
            with patch.object(offline,"HELPER",wrapper),self.assertRaisesRegex(RuntimeError,"cleanup could not be verified"):
                with offline.offline_copied_executable(copied,root/"evidence"):
                    pass
            record=json.loads((root/"evidence/report.json").read_text())
            self.assertEqual(record["status"],"FAIL")
            self.assertFalse(record["cleanup_verified"])
            self.assertIn("cleanup_error",record)

    def test_inbox_host_discovers_required_commands_through_python(self):
        home=Path(os.environ["SystemRoot"])/"System32/WindowsPowerShell/v1.0"
        environment=os.environ.copy();environment["PSModulePath"]=str(home/"Modules")
        result=subprocess.run([str(home/"powershell.exe"),"-NoLogo","-NoProfile","-NonInteractive",
            "-Command","$ErrorActionPreference='Stop'; Get-Command Get-NetFirewallRule,Get-NetFirewallApplicationFilter,Get-NetFirewallProfile,New-NetFirewallRule,Remove-NetFirewallRule,Get-Service,ConvertFrom-Json,ConvertTo-Json | Select-Object Name | ConvertTo-Json"],
            env=environment,capture_output=True,text=True,timeout=30)
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual(len(json.loads(result.stdout)),8)

    def test_early_probe_copies_seed_without_executing_or_claiming_shipping_qualification(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root)
            identity=hashlib.sha256(source.read_bytes()).hexdigest()
            with patch.object(offline,"HELPER",wrapper):
                result=offline.helper_probe(source,root/"early-probe")
            self.assertEqual(result["status"],"PASS",result.get("error"))
            self.assertEqual(result["scope"],"HELPER_PROBE_ONLY_NOT_SHIPPING_QUALIFICATION")
            self.assertFalse(result["seed_executed"])
            self.assertFalse(result["shipping_qualification"])
            self.assertFalse(result["release_verdict"])
            self.assertEqual(result["initial_product_files"],["openc.exe"])
            self.assertNotEqual(result["source_executable"],result["copied_executable"])
            self.assertEqual(hashlib.sha256(source.read_bytes()).hexdigest(),identity)
            require_offline_pass(result["offline"],Path(result["copied_executable"]),identity)
            self.assertFalse(state.exists())

    def test_early_probe_cli_returns_failure_for_unenforced_rule(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root,"unenforced")
            with patch.object(offline,"HELPER",wrapper),patch.object(sys,"argv",
                    ["probe","--probe-executable",str(source),"--output",str(root/"probe")]):
                self.assertEqual(offline.main(),1)
            result=json.loads((root/"probe/helper-probe.json").read_text())
            self.assertEqual(result["status"],"FAIL")
            self.assertFalse(result["seed_executed"])
            self.assertTrue(result["offline"]["cleanup_verified"])
            self.assertFalse(state.exists())

    def test_explicit_mixed_array_denial_is_retained_before_rollback(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root,"unenforced")
            with patch.object(offline,"HELPER",wrapper):
                result=offline.helper_probe(source,root/"probe")
            self.assertEqual(result["status"],"FAIL")
            create=json.loads((root/"probe/offline/create.json").read_text(encoding="utf-8-sig"))
            snapshots=[r for r in create["observations"] if r["phase"]=="active-rule"]
            self.assertEqual(len(snapshots),1)  # explicit denial never waits
            raw=snapshots[0]["rules"][0]["EnforcementStatus"]
            self.assertEqual(raw["type"],"System.UInt16[]")
            self.assertEqual([x["value"] for x in raw["values"]],[1,16])
            self.assertTrue(create["rollback_verified"])

    def test_unproven_status_can_propagate_to_full_with_all_samples_retained(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root,"delayed-full")
            with patch.object(offline,"HELPER",wrapper):
                result=offline.helper_probe(source,root/"probe")
            self.assertEqual(result["status"],"PASS",result.get("error"))
            for operation in ("create","verify"):
                response=result["offline"][operation]["response"]
                snapshots=[r for r in response["observations"] if r["phase"]=="active-rule"]
                self.assertEqual([r["attempt"] for r in snapshots],[1,2,3])
                values=[[e["value"] for e in r["rules"][0]["EnforcementStatus"]["values"]] if r["rules"] else [] for r in snapshots]
                self.assertEqual(values,[[],[],[1,1,1]])

    def test_empty_status_never_becomes_a_pass_and_bounded_wait_is_retained(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root,"empty-status")
            with patch.object(offline,"HELPER",wrapper):
                result=offline.helper_probe(source,root/"probe")
            self.assertEqual(result["status"],"FAIL")
            create=json.loads((root/"probe/offline/create.json").read_text(encoding="utf-8-sig"))
            self.assertIn("bounded 5000ms",create["error"])
            snapshots=[r for r in create["observations"] if r["phase"]=="active-rule"]
            self.assertLessEqual(len(snapshots),26)
            self.assertGreater(len(snapshots),1)
            self.assertTrue(all(r["rules"][0]["EnforcementStatus"]["values"]==[] for r in snapshots))
            self.assertTrue(create["rollback_verified"])

    def test_wrong_action_and_noninteger_status_do_not_wait_or_pass(self):
        for fault in ("wrong-action","boolean-status","float-status","mixed-disabled","unknown-status","array-direction","boolean-direction"):
            with self.subTest(fault=fault),tempfile.TemporaryDirectory() as temporary:
                root=Path(temporary);source,wrapper,state=self.fixture(root,fault)
                with patch.object(offline,"HELPER",wrapper):
                    result=offline.helper_probe(source,root/"probe")
                self.assertEqual(result["status"],"FAIL")
                create=json.loads((root/"probe/offline/create.json").read_text(encoding="utf-8-sig"))
                snapshots=[r for r in create["observations"] if r["phase"]=="active-rule"]
                self.assertEqual(len(snapshots),1)
                self.assertTrue(create["rollback_verified"])

    def test_single_and_multiple_raw_full_values_use_real_microsoft_formatter(self):
        for fault,count in (("single-full",1),("double-full",2)):
            with self.subTest(fault=fault),tempfile.TemporaryDirectory() as temporary:
                root=Path(temporary);source,wrapper,state=self.fixture(root,fault)
                with patch.object(offline,"HELPER",wrapper):
                    result=offline.helper_probe(source,root/"probe")
                self.assertEqual(result["status"],"PASS",result.get("error"))
                raw=result["offline"]["create"]["response"]["evidence"]["active_rule"]["enforcement_status_raw"]
                self.assertEqual([x["value"] for x in raw["values"]],[1]*count)
                self.assertEqual([x["text"] for x in raw["adapter"]["values"]],["Enforced"]*count)

    def test_profile_not_configured_is_not_truthy_enabled(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root,"unconfigured-profile")
            with patch.object(offline,"HELPER",wrapper):
                result=offline.helper_probe(source,root/"probe")
            self.assertEqual(result["status"],"FAIL")
            create=json.loads((root/"probe/offline/create.json").read_text(encoding="utf-8-sig"))
            self.assertIn("profiles must all",create["error"])
            profiles=next(r for r in create["observations"] if r["phase"]=="profiles")
            self.assertEqual(profiles["raw_profiles"][2]["Enabled"]["values"][0]["value"],2)
            self.assertTrue(create["rollback_verified"])

    def test_inactive_profile_reason_is_consistent_with_public_active_mask(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root,"inactive-profile")
            with patch.object(offline,"HELPER",wrapper):
                result=offline.helper_probe(source,root/"probe")
            self.assertEqual(result["status"],"PASS",result.get("error"))
            for operation in ("create","verify"):
                evidence=result["offline"][operation]["response"]["evidence"]
                self.assertEqual(evidence["active_profile_mask"],4)
                self.assertEqual([(p["name"],p["active"]) for p in evidence["active_profile_evidence"]],
                                 [("Domain",False),("Private",False),("Public",True)])
                raw=evidence["active_rule"]["enforcement_status_raw"]
                self.assertEqual([x["value"] for x in raw["values"]],[5,1])
                self.assertEqual([x["text"] for x in raw["adapter"]["values"]],["ProfileInactive","Enforced"])
            removal=result["offline"]["remove"]["response"]
            snapshot=next(r for r in removal["observations"] if r["phase"]=="remove-before")
            self.assertEqual(snapshot["persistent_rules"][0]["EnforcementStatus"]["values"][0]["value"],0)
            self.assertFalse(state.exists())

    def test_inactive_reason_and_denials_cannot_pass_in_inconsistent_context(self):
        for fault in ("all-active-inactive","all-inactive","mixed-zero","zero-status","local-merge-disabled","duplicate-profile"):
            with self.subTest(fault=fault),tempfile.TemporaryDirectory() as temporary:
                root=Path(temporary);source,wrapper,state=self.fixture(root,fault)
                with patch.object(offline,"HELPER",wrapper):
                    result=offline.helper_probe(source,root/"probe")
                self.assertEqual(result["status"],"FAIL")
                create=json.loads((root/"probe/offline/create.json").read_text(encoding="utf-8-sig"))
                self.assertTrue(create["rollback_verified"])
                self.assertTrue(any("profile" in r["phase"] for r in create["observations"]))
                self.assertFalse(state.exists())

    def test_bad_com_profile_masks_fail_closed_with_raw_types(self):
        for fault in ("mask-zero","mask-eight","mask-bool","mask-float","mask-string","mask-null","mask-negative","mask-huge","mask-array"):
            with self.subTest(fault=fault),tempfile.TemporaryDirectory() as temporary:
                root=Path(temporary);source,wrapper,state=self.fixture(root,fault)
                with patch.object(offline,"HELPER",wrapper):
                    result=offline.helper_probe(source,root/"probe")
                self.assertEqual(result["status"],"FAIL")
                create=json.loads((root/"probe/offline/create.json").read_text(encoding="utf-8-sig"))
                self.assertIn("integer active profile mask",create["error"])
                mask=next(r for r in create["observations"] if r["phase"]=="initial-profile-context")
                self.assertIn("current_profile_types",mask)
                self.assertTrue(create["rollback_verified"])

    def test_changed_active_mask_revalidates_instead_of_accepting_stale_rule(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root,"mask-change")
            with patch.object(offline,"HELPER",wrapper):
                result=offline.helper_probe(source,root/"probe")
            self.assertEqual(result["status"],"FAIL")
            create=json.loads((root/"probe/offline/create.json").read_text(encoding="utf-8-sig"))
            change=next(r for r in create["observations"] if r["phase"]=="active-profile-changed")
            self.assertEqual((change["before"],change["after"]),(4,7))
            self.assertTrue(change["revalidation_required"])
            self.assertTrue(create["rollback_verified"])

    def test_multiple_active_bits_and_all_active_full_contexts(self):
        for fault,mask,names in (("multi-active",3,["Domain","Private"]),("all-active-full",7,["Domain","Private","Public"])):
            with self.subTest(fault=fault),tempfile.TemporaryDirectory() as temporary:
                root=Path(temporary);source,wrapper,state=self.fixture(root,fault)
                with patch.object(offline,"HELPER",wrapper):
                    result=offline.helper_probe(source,root/"probe")
                self.assertEqual(result["status"],"PASS",result.get("error"))
                evidence=result["offline"]["create"]["response"]["evidence"]
                self.assertEqual(evidence["active_profile_mask"],mask)
                self.assertEqual([p["name"] for p in evidence["active_profile_evidence"] if p["active"]],names)
                self.assertEqual(evidence["active_rule"]["enforcement_status"],"FullOnActiveProfiles")

    def test_com_enabled_and_excluded_interface_getters_fail_closed(self):
        for fault,error in (("com-disabled","Boolean true"),("com-enabled-integer","Boolean true"),
                            ("excluded-interface","interface aliases"),("unknown-exclusion","interface aliases")):
            with self.subTest(fault=fault),tempfile.TemporaryDirectory() as temporary:
                root=Path(temporary);source,wrapper,state=self.fixture(root,fault)
                with patch.object(offline,"HELPER",wrapper):
                    result=offline.helper_probe(source,root/"probe")
                self.assertEqual(result["status"],"FAIL")
                create=json.loads((root/"probe/offline/create.json").read_text(encoding="utf-8-sig"))
                self.assertIn(error,create["error"])
                getters=[r for r in create["observations"] if r["phase"].endswith("-firewall-enabled") or r["phase"].endswith("-excluded-interfaces")]
                self.assertTrue(getters)
                self.assertTrue(all(r["read_only"] is True and r["bit"]==4 for r in getters))
                self.assertTrue(create["rollback_verified"])

    def test_null_or_empty_interface_exclusion_does_not_invent_an_excluded_alias(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);source,wrapper,state=self.fixture(root,"empty-exclusion")
            with patch.object(offline,"HELPER",wrapper):
                result=offline.helper_probe(source,root/"probe")
            self.assertEqual(result["status"],"PASS",result.get("error"))
            evidence=result["offline"]["create"]["response"]["evidence"]
            active=[p for p in evidence["active_profile_evidence"] if p["active"]]
            self.assertTrue(all(p["com_firewall_enabled"] is True for p in active))
            self.assertEqual(active[0]["com_excluded_interfaces"]["values"][0]["value"],"")


if __name__=="__main__":
    unittest.main()
