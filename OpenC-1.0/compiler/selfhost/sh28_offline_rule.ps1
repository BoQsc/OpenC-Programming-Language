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
function SaveResponse {
    $script:result | ConvertTo-Json -Depth 14 | Set-Content -LiteralPath $ResponsePath -Encoding utf8
}
function CimField($object,[string]$name) {
    if ($object -is [Microsoft.Management.Infrastructure.CimInstance]) {
        return $object.PSBase.CimInstanceProperties[$name]
    }
    return $null
}
function FieldValue($object,[string]$name) {
    $cim = CimField $object $name
    if ($null -ne $cim) { return ,$cim.Value }
    if ($object -is [Microsoft.Management.Infrastructure.CimInstance]) { return $null }
    $property = $object.PSObject.Properties[$name]
    if ($null -eq $property) { return $null }
    return ,$property.Value
}
function DescribeValue($value) {
    $type = $null; if ($null -ne $value) { $type = $value.GetType().FullName }
    return @{type=$type;values=@(foreach ($entry in @($value)) {
        $entryType = $null; if ($null -ne $entry) { $entryType = $entry.GetType().FullName }
        @{type=$entryType;value=$entry;text=[string]$entry}
    })}
}
function RawProperty($object,[string]$name) {
    $cim = CimField $object $name
    $property = $object.PSObject.Properties[$name]
    if ($null -eq $cim -and $null -eq $property) { return @{present=$false;property_name=$name} }
    $cimType = $null; $source = 'PowerShell property'
    if ($null -ne $cim) {
        $value = $cim.Value; $cimType = [string]$cim.CimType; $source = 'CimInstanceProperties'
    } else {
        try { $value = $property.Value }
        catch {
            return @{present=$true;property_name=$name;cim_type=$null;source='PowerShell property';
                     type=$null;values=@();adapter_error=$_.Exception.Message}
        }
    }
    $description = DescribeValue $value
    $description.present = $true; $description.property_name = $name
    $description.cim_type = $cimType; $description.source = $source
    if ($null -ne $cim -and $null -ne $property) {
        try { $description.adapter = DescribeValue $property.Value }
        catch { $description.adapter_error = $_.Exception.Message }
    }
    return $description
}
function IsInteger($value) {
    return ($value -is [Enum] -or $value -is [byte] -or $value -is [sbyte] -or
            $value -is [int16] -or $value -is [uint16] -or $value -is [int32] -or
            $value -is [uint32] -or $value -is [int64] -or $value -is [uint64])
}
function ScalarIs($value,[string]$label,[decimal]$number) {
    if ($value -is [string]) { return ($value -ceq $label -or $value -ceq [string]$number) }
    if (IsInteger $value) { return [decimal]$value -eq $number }
    # Null, arrays, Boolean and floating point are never enum scalars.
    return $false
}
function AnyProfile($rule) {
    $profiles = RawProperty $rule 'Profiles'
    $profile = RawProperty $rule 'Profile'
    if (!$profiles.present -and !$profile.present) { return $false }
    if ($profiles.present -and !(ScalarIs (FieldValue $rule 'Profiles') 'Any' 0)) { return $false }
    if ($profile.present -and !(ScalarIs $rule.PSObject.Properties['Profile'].Value 'Any' 0)) { return $false }
    return $true
}
function RawRules($rules) {
    return @(foreach ($rule in $rules) {
        $row = @{}
        foreach ($name in @('Name','InstanceID','Direction','Action','Enabled','Profiles','Profile','PrimaryStatus',
                             'EnforcementStatus','Status','StatusCode','PolicyStoreSource','PolicyStoreSourceType')) {
            $row[$name] = RawProperty $rule $name
        }
        $row
    })
}
function Observe($row) {
    $script:result.observations += @($row)
    # Persist before any assertion, rollback or provider call can throw.
    SaveResponse
}
function EnforcementState($rule) {
    # MSFT_NetFirewallRule.EnforcementStatus is uint16 ARRAY, Full=1.
    # Never stringify the array as a scalar or accept Full mixed with denial.
    # The NetSecurity ETS adapter formats this property; read the actual CIM
    # uint16[] first rather than the formatted EnforcementStatus ScriptProperty.
    $value = FieldValue $rule 'EnforcementStatus'
    $values = @($value)
    if ($values.Count -eq 0) { return 'Unproven' }
    $unproven = $false
    foreach ($entry in $values) {
        if ($null -eq $entry) { $unproven=$true; continue }
        if ($entry -is [string]) {
            if ($entry -ceq 'Full' -or $entry -ceq '1') { continue }
            if ($entry -ceq '' -or $entry -ceq 'NotApplicable' -or $entry -ceq 'Invalid' -or $entry -ceq '0') {
                $unproven=$true; continue
            }
            return 'Denied'
        }
        if (IsInteger $entry) {
            if ([decimal]$entry -eq 1) { continue }
            if ([decimal]$entry -eq 0) { $unproven=$true; continue }
        }
        return 'Denied'
    }
    if ($unproven) { return 'Unproven' }
    return 'Full'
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
    Observe @{phase='application-filter';applications=@($applications | ForEach-Object { RawProperty $_ 'Program' })}
    if ($applications.Count -ne 1 -or
        ![string]::Equals([string]$applications[0].Program,$program,[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Owned firewall rule does not match the exact executable path'
    }
}
function RemoveOwned {
    $rules = @(OwnedRules 'PersistentStore')
    Observe @{phase='remove-before';persistent_count=$rules.Count;persistent_rules=@(RawRules $rules)}
    foreach ($rule in $rules) {
        CheckProgram $rule
        Remove-NetFirewallRule -PolicyStore PersistentStore -Name $ruleName -ErrorAction Stop
    }
    $persistent = @(OwnedRules 'PersistentStore'); $active = @(OwnedRules 'ActiveStore')
    Observe @{phase='remove-after';persistent_count=$persistent.Count;active_count=$active.Count;
              persistent_rules=@(RawRules $persistent);active_rules=@(RawRules $active)}
    if ($persistent.Count -ne 0 -or $active.Count -ne 0) {
        throw 'Owned firewall rule cleanup could not be verified'
    }
}
function VerifyActive {
    $actualHash = ProgramHash
    Observe @{phase='identity';sha256=$actualHash;expected_sha256=[string]$request.sha256}
    if ($actualHash -ne [string]$request.sha256) { throw 'Copied executable changed' }
    $service = Get-Service -Name MpsSvc -ErrorAction Stop
    Observe @{phase='service';status=(RawProperty $service 'Status')}
    if ([string]$service.Status -ne 'Running') { throw 'Windows Firewall MpsSvc is not running' }
    $profiles = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)
    Observe @{phase='profiles';profiles=@($profiles | Select-Object Name,Enabled,AllowLocalFirewallRules);
              raw_profiles=@($profiles | ForEach-Object {
                  @{Name=(RawProperty $_ 'Name');Enabled=(RawProperty $_ 'Enabled');
                    AllowLocalFirewallRules=(RawProperty $_ 'AllowLocalFirewallRules')}
              })}
    if ($profiles.Count -ne 3 -or @($profiles | Where-Object { !(ScalarIs (FieldValue $_ 'Enabled') 'True' 1) }).Count -ne 0) {
        throw 'All active policy profiles must already have Windows Firewall enabled; no profiles are changed'
    }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $attempt = 0
    while ($true) {
        $attempt += 1
        $rules = @(OwnedRules 'ActiveStore')
        Observe @{phase='active-rule';attempt=$attempt;elapsed_ms=$timer.ElapsedMilliseconds;
                  trace_policy_store=$false;rule_count=$rules.Count;rules=@(RawRules $rules)}
        if ($rules.Count -gt 1) { throw 'Exact owned rule is ambiguous in effective ActiveStore policy' }
        if ($rules.Count -eq 1) {
            $rule = $rules[0]
            CheckProgram $rule
            if (!(ScalarIs (FieldValue $rule 'Direction') 'Outbound' 2) -or
                !(ScalarIs (FieldValue $rule 'Action') 'Block' 4) -or
                !(ScalarIs (FieldValue $rule 'Enabled') 'True' 1) -or !(AnyProfile $rule)) {
                throw 'Owned outbound block has incorrect active policy attributes'
            }
            $enforcement = EnforcementState $rule
            $primary = FieldValue $rule 'PrimaryStatus'
            $primaryOK = ScalarIs $primary 'OK' 1
            $primaryUnknown = ($null -eq $primary -or ($primary -is [string] -and $primary -ceq '') -or
                              (ScalarIs $primary 'Unknown' 0))
            if ($enforcement -eq 'Denied' -or (!$primaryOK -and !$primaryUnknown)) {
                throw 'Owned outbound block is not fully enforced by active policy'
            }
            if ($enforcement -eq 'Full' -and $primaryOK) { break }
        }
        # Only absence/unknown enforcement can be propagation. Explicit policy
        # denial or wrong identity/attributes fails immediately, never retried.
        if ($timer.ElapsedMilliseconds -ge 5000 -or $attempt -ge 26) {
            throw 'Owned outbound block Full enforcement not observed within bounded 5000ms policy wait'
        }
        [Threading.Thread]::Sleep(200)
    }
    return @{
        rule_name=$ruleName; program=$program; sha256=$actualHash; service=[string]$service.Status
        profiles=@($profiles | Select-Object Name,Enabled,AllowLocalFirewallRules)
        active_rule=@{direction='Outbound';action='Block';enabled='True';
            profile='Any';primary_status='OK';enforcement_status='Full';
            enforcement_status_raw=(RawProperty $rule 'EnforcementStatus')}
    }
}
$result = @{schema='openc.sh28.offline_rule.v1';operation=$Operation;status='FAIL';rule_name=$ruleName;program=$program;
            observations=@()}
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
SaveResponse
exit $exitCode
