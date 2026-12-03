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
    $fieldProfile = RawProperty $rule 'Profile'
    if (!$profiles.present -and !$fieldProfile.present) { return $false }
    if ($profiles.present -and !(ScalarIs (FieldValue $rule 'Profiles') 'Any' 0)) { return $false }
    if ($fieldProfile.present -and !(ScalarIs $rule.PSObject.Properties['Profile'].Value 'Any' 0)) { return $false }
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
function CurrentProfileContext($profiles,[string]$phase) {
    $policy = $null
    try {
        $policy = New-Object -ComObject HNetCfg.FwPolicy2 -ErrorAction Stop
        $mask = $policy.CurrentProfileTypes
        Observe @{phase=$phase;source='HNetCfg.FwPolicy2.CurrentProfileTypes';read_only=$true;
                  current_profile_types=(DescribeValue $mask);utc=[DateTime]::UtcNow.ToString('o')}
        if (!(IsInteger $mask) -or [decimal]$mask -lt 1 -or [decimal]$mask -gt 7) {
            throw 'CurrentProfileTypes must be an integer active profile mask in 1..7'
        }
        $rows = @(foreach ($name in @('Domain','Private','Public')) {
            $bit = 1; if ($name -eq 'Private') { $bit=2 }; if ($name -eq 'Public') { $bit=4 }
            $matching = @($profiles | Where-Object { (FieldValue $_ 'Name') -ceq $name })
            $enabled = $false; $merge = $null; $disabledInterfaces = $null
            if ($matching.Count -eq 1) {
                $enabled = ScalarIs (FieldValue $matching[0] 'Enabled') 'True' 1
                $merge = RawProperty $matching[0] 'AllowLocalFirewallRules'
                $disabledInterfaces = RawProperty $matching[0] 'DisabledInterfaceAliases'
            }
            @{name=$name;bit=$bit;active=(([int]$mask -band $bit) -ne 0);
              matching_profiles=$matching.Count;enabled=$enabled;
              local_rule_merge=$merge;disabled_interface_aliases=$disabledInterfaces}
        })
        Observe @{phase=($phase+'-decoded');active_mask=$mask;profiles=$rows;
                  enforcement_array_is_not_a_per_profile_vector=$true}
        if ($profiles.Count -ne 3 -or @($rows | Where-Object { $_.matching_profiles -ne 1 -or !$_.enabled }).Count -ne 0) {
            throw 'Exactly named Domain Private Public profiles must all have firewall enabled'
        }
        foreach ($row in $rows) {
            if ($row.active) {
                # These are read-only indexed COM property getters. NetSecurity
                # ActiveStore remains mandatory; local COM settings alone are
                # never treated as proof of effective GPO policy.
                $firewallEnabled = $policy.FirewallEnabled($row.bit)
                Observe @{phase=($phase+'-firewall-enabled');profile=$row.name;bit=$row.bit;
                          source='HNetCfg.FwPolicy2.FirewallEnabled';read_only=$true;
                          value=(DescribeValue $firewallEnabled)}
                if ($firewallEnabled -isnot [bool] -or !$firewallEnabled) {
                    throw 'Currently active profile COM FirewallEnabled must be Boolean true'
                }
                $excludedInterfaces = $policy.ExcludedInterfaces($row.bit)
                Observe @{phase=($phase+'-excluded-interfaces');profile=$row.name;bit=$row.bit;
                          source='HNetCfg.FwPolicy2.ExcludedInterfaces';read_only=$true;
                          value=(DescribeValue $excludedInterfaces)}
                foreach ($excluded in @($excludedInterfaces)) {
                    if ($null -ne $excluded -and ($excluded -isnot [string] -or $excluded.Length -ne 0)) {
                        throw 'Currently active profile has excluded or unrecognized interface aliases'
                    }
                }
                $row.com_firewall_enabled = $firewallEnabled
                $row.com_excluded_interfaces = DescribeValue $excludedInterfaces
                $matchingProfile = @($profiles | Where-Object { (FieldValue $_ 'Name') -ceq $row.name })[0]
                if (ScalarIs (FieldValue $matchingProfile 'AllowLocalFirewallRules') 'False' 0) {
                    throw 'Currently active profile explicitly disallows local firewall rules'
                }
            }
        }
        return @{mask=[int]$mask;profiles=$rows}
    } catch {
        Observe @{phase=($phase+'-error');error=$_.Exception.Message}
        throw
    } finally {
        if ($null -ne $policy -and [Runtime.InteropServices.Marshal]::IsComObject($policy)) {
            [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($policy)
        }
    }
}
function EnforcementState($rule,[int]$activeMask) {
    # MSFT_NetFirewallRule.EnforcementStatus is uint16 ARRAY, Full=1.
    # Never stringify the array as a scalar or accept Full mixed with denial.
    # The NetSecurity ETS adapter formats this property; read the actual CIM
    # uint16[] first rather than the formatted EnforcementStatus ScriptProperty.
    $value = FieldValue $rule 'EnforcementStatus'
    $values = @($value)
    if ($values.Count -eq 0) { return 'Unproven' }
    $unproven = $false; $full = $false
    foreach ($entry in $values) {
        if ($null -eq $entry) { $unproven=$true; continue }
        if ($entry -is [string]) {
            if ($entry -ceq 'Full' -or $entry -ceq '1') { $full=$true; continue }
            if (($entry -ceq 'InactiveProfile' -or $entry -ceq '5') -and $activeMask -ne 7) { continue }
            if ($entry -ceq '') { $unproven=$true; continue }
            return 'Denied'
        }
        if (IsInteger $entry) {
            if ([decimal]$entry -eq 1) { $full=$true; continue }
            if ([decimal]$entry -eq 5 -and $activeMask -ne 7) { continue }
        }
        return 'Denied'
    }
    if ($unproven) { return 'Unproven' }
    if (!$full) { return 'Denied' }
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
    $initialContext = CurrentProfileContext $profiles 'initial-profile-context'
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $attempt = 0
    while ($true) {
        $attempt += 1
        $profiles = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)
        $context = CurrentProfileContext $profiles 'active-profile-context'
        $rules = @(OwnedRules 'ActiveStore')
        Observe @{phase='active-rule';attempt=$attempt;elapsed_ms=$timer.ElapsedMilliseconds;
                  active_profile_mask=$context.mask;profile_evidence=$context.profiles;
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
            $enforcement = EnforcementState $rule $context.mask
            $primary = FieldValue $rule 'PrimaryStatus'
            $primaryOK = ScalarIs $primary 'OK' 1
            $primaryUnknown = ($null -eq $primary -or ($primary -is [string] -and $primary -ceq '') -or
                              (ScalarIs $primary 'Unknown' 0))
            if ($enforcement -eq 'Denied' -or (!$primaryOK -and !$primaryUnknown)) {
                throw 'Owned outbound block is not fully enforced by active policy'
            }
            if ($enforcement -eq 'Full' -and $primaryOK) {
                $profiles = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)
                $confirmed = CurrentProfileContext $profiles 'active-profile-confirmation'
                if ($confirmed.mask -eq $context.mask) { break }
                Observe @{phase='active-profile-changed';before=$context.mask;after=$confirmed.mask;revalidation_required=$true}
            }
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
        active_profile_mask=$confirmed.mask;active_profile_evidence=$confirmed.profiles;
        enforcement_predicate='active-profiles-v2: nonempty raw codes, at least one Full=1; only 1/5; 5 requires inactive profile (mask != 7); stable valid COM mask; Any rule; all three profiles enabled; active COM Boolean enabled and no excluded interfaces'
        active_rule=@{direction='Outbound';action='Block';enabled='True';
            profile='Any';primary_status='OK';enforcement_status='FullOnActiveProfiles';
            enforcement_scope='stable observed CurrentProfileTypes';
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
