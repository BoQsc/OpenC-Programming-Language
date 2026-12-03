"""Windows helper regressions: real PowerShell, simulated firewall cmdlets.

These tests never create a firewall rule and do not claim offline qualification.
The actual helper's hash, active-policy validation, rollback and cleanup execute.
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
$global:offlineTestState='STATE'
$global:offlineTestFault='FAULT'
$global:offlineTestProgram=(Get-Content -Raw -LiteralPath $RequestPath | ConvertFrom-Json).program
function Get-FileHash { throw 'Get-FileHash MUST NOT be called by the helper' }
function Get-NetFirewallRule {
    [CmdletBinding()]param([string]$PolicyStore,[string]$Name)
    if (![IO.File]::Exists($global:offlineTestState)) {
        if (!($global:offlineTestFault -eq 'active-stuck' -and $PolicyStore -eq 'ActiveStore' -and
              [IO.File]::Exists($global:offlineTestState+'.created'))) { return }
    }
    $enforcement='Full';if ($global:offlineTestFault -eq 'unenforced') {$enforcement='NotApplicable'}
    [pscustomobject]@{Name=$Name;Direction='Outbound';Action='Block';Enabled='True';Profile='Any';
        PrimaryStatus='OK';EnforcementStatus=$enforcement}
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
        $enabled='True'
        if ($global:offlineTestFault -eq 'disabled-profile' -and $name -eq 'Public') {$enabled='False'}
        [pscustomobject]@{Name=$name;Enabled=$enabled;AllowLocalFirewallRules='True'}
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
        for fault,error in (("unenforced","not fully enforced"),("disabled-profile","profiles must already")):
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


if __name__=="__main__":
    unittest.main()
