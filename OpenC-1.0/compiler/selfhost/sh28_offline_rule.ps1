param(
    [Parameter(Mandatory=$true)][ValidateSet('create','verify','remove')][string]$Operation,
    [Parameter(Mandatory=$true)][string]$RequestPath,
    [Parameter(Mandatory=$true)][string]$ResponsePath
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$request = Get-Content -Raw -LiteralPath $RequestPath | ConvertFrom-Json
$ruleName = [string]$request.rule_name
$program = [IO.Path]::GetFullPath([string]$request.program)
$ownedDirectory = [IO.Path]::GetFullPath([string]$request.owned_directory)
if ($ruleName -notmatch '^OpenC-SH28-Offline-[0-9a-f]{32}$') { throw 'Invalid owned firewall rule name' }
if ([string]$request.sha256 -notmatch '^[0-9a-f]{64}$') { throw 'Invalid executable identity' }
if (![string]::Equals([IO.Path]::GetDirectoryName($program),$ownedDirectory,[StringComparison]::OrdinalIgnoreCase) -or
    [IO.Path]::GetFileName($program) -ne 'openc.exe') { throw 'Rule must target the exact owned copy of openc.exe' }

function ProgramHash {
    # No Get-FileHash autoload: an inherited PS7 module path can hide that
    # Windows PowerShell cmdlet. Stream the complete file through .NET SHA256.
    $stream = [IO.File]::OpenRead($program)
    $sha256 = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha256.ComputeHash($stream)).Replace('-','').ToLowerInvariant() }
    finally { $sha256.Dispose(); $stream.Dispose() }
}
function OwnedRules([string]$store) {
    try { return @(Get-NetFirewallRule -PolicyStore $store -Name $ruleName -ErrorAction Stop) }
    catch {
        if ($_.CategoryInfo.Category -eq 'ObjectNotFound') { return @() }
        throw
    }
}
function CheckProgram($rule) {
    $applications = @(Get-NetFirewallApplicationFilter -AssociatedNetFirewallRule $rule -ErrorAction Stop)
    if ($applications.Count -ne 1 -or
        ![string]::Equals([string]$applications[0].Program,$program,[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Owned firewall rule does not match the exact executable path'
    }
}
function RemoveOwned {
    $rules = @(OwnedRules 'PersistentStore')
    foreach ($rule in $rules) {
        CheckProgram $rule
        Remove-NetFirewallRule -PolicyStore PersistentStore -Name $ruleName -ErrorAction Stop
    }
    if (@(OwnedRules 'PersistentStore').Count -ne 0 -or @(OwnedRules 'ActiveStore').Count -ne 0) {
        throw 'Owned firewall rule cleanup could not be verified'
    }
}
function VerifyActive {
    $actualHash = ProgramHash
    if ($actualHash -ne [string]$request.sha256) { throw 'Copied executable changed' }
    $service = Get-Service -Name MpsSvc -ErrorAction Stop
    if ([string]$service.Status -ne 'Running') { throw 'Windows Firewall MpsSvc is not running' }
    $profiles = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)
    if ($profiles.Count -ne 3 -or @($profiles | Where-Object { [string]$_.Enabled -ne 'True' }).Count -ne 0) {
        throw 'All active policy profiles must already have Windows Firewall enabled; no profiles are changed'
    }
    $rules = @(OwnedRules 'ActiveStore')
    if ($rules.Count -ne 1) { throw 'Exact owned rule is absent or ambiguous in effective ActiveStore policy' }
    $rule = $rules[0]
    CheckProgram $rule
    if ([string]$rule.Direction -ne 'Outbound' -or [string]$rule.Action -ne 'Block' -or
        [string]$rule.Enabled -ne 'True' -or [string]$rule.Profile -ne 'Any' -or
        [string]$rule.PrimaryStatus -ne 'OK' -or [string]$rule.EnforcementStatus -ne 'Full') {
        throw 'Owned outbound block is not fully enforced by active policy'
    }
    return @{
        rule_name=$ruleName; program=$program; sha256=$actualHash; service=[string]$service.Status
        profiles=@($profiles | Select-Object Name,Enabled,AllowLocalFirewallRules)
        active_rule=@{direction=[string]$rule.Direction;action=[string]$rule.Action;enabled=[string]$rule.Enabled;
            profile=[string]$rule.Profile;primary_status=[string]$rule.PrimaryStatus;enforcement_status=[string]$rule.EnforcementStatus}
    }
}
$result = @{schema='openc.sh28.offline_rule.v1';operation=$Operation;status='FAIL';rule_name=$ruleName;program=$program}
$exitCode = 1
try {
    if ($Operation -eq 'create') {
        if (@(OwnedRules 'PersistentStore').Count -ne 0 -or @(OwnedRules 'ActiveStore').Count -ne 0) {
            throw 'Owned firewall name already exists; refusing to alter an existing rule'
        }
        $actualHash = ProgramHash
        if ($actualHash -ne [string]$request.sha256) { throw 'Copied executable identity differs' }
        try {
            New-NetFirewallRule -PolicyStore PersistentStore -Name $ruleName -DisplayName $ruleName `
                -Description 'Temporary OpenC SH28 qualification; exact owned copied executable only' `
                -Direction Outbound -Action Block -Enabled True -Profile Any -Program $program -Protocol Any | Out-Null
            $result.evidence = VerifyActive
        } catch {
            $creationError = $_.Exception.Message
            try { RemoveOwned; $result.rollback_verified = $true }
            catch { $result.rollback_error = $_.Exception.Message }
            throw $creationError
        }
    } elseif ($Operation -eq 'verify') {
        $result.evidence = VerifyActive
    } else {
        RemoveOwned
        $result.rule_absent_from_active_and_persistent_stores = $true
    }
    $result.status = 'PASS'
    $exitCode = 0
} catch { $result.error = $_.Exception.Message }
$result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ResponsePath -Encoding utf8
exit $exitCode
