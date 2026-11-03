# scripts/probe_passkey_config.ps1 - PASSKEY-AUTH drift guard.
#
# WHY: CLI 2.109.1 SILENTLY IGNORES [auth.passkey] / [auth.webauthn] on
# `supabase config push` (supabase/config.toml apply tombstone, 2026-10-07):
# the push reported auth=updated while the live probe still answered
# passkey_disabled. Until the CLI supports those sections, ANY config push
# can silently reset passkeys. Run this AFTER EVERY push.
#
# Probe = the same call the shop app makes for anon passkey sign-in:
#   POST {url}/auth/v1/passkeys/authentication/options
#   headers: apikey only (no Bearer)
#   enabled  -> HTTP 200 + challenge_id (+ options.rpId)
#   disabled -> HTTP 400 + error_code "passkey_disabled"
#
# Inputs: -Url      or env SUPABASE_URL
#         -AnonKey  or env SUPABASE_ANON_KEY
# The anon key is publishable, but runbook/CI output should not carry keys:
# it is never printed.
#
# Exit 0 = endpoint enabled (2xx and no passkey_disabled marker).
# Exit 1 = disabled, unverifiable, or bad input.
#
# PS 5.1 compatible (no PS7-only syntax). ASCII only (no BOM needed).

param(
    [string]$Url = $env:SUPABASE_URL,
    [string]$AnonKey = $env:SUPABASE_ANON_KEY
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($Url)) {
    Write-Host 'probe_passkey_config: FAIL - missing project URL. Set SUPABASE_URL or pass -Url.'
    exit 1
}
if ([string]::IsNullOrWhiteSpace($AnonKey)) {
    Write-Host 'probe_passkey_config: FAIL - missing anon key. Set SUPABASE_ANON_KEY or pass -AnonKey.'
    exit 1
}

$Url = $Url.Trim().TrimEnd('/')
if (($Url -notlike 'https://*') -and ($Url -notlike 'http://*')) {
    Write-Host 'probe_passkey_config: FAIL - URL must start with https:// (http:// only for local dev).'
    exit 1
}

# TLS 1.2: Windows PowerShell 5.1 does not always default to it.
try {
    [Net.ServicePointManager]::SecurityProtocol = `
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
    # Older .NET: keep the platform default.
}

$probeUri = $Url + '/auth/v1/passkeys/authentication/options'
$headers = @{ apikey = $AnonKey }

$status = 0
$raw = ''

try {
    $resp = Invoke-WebRequest -Uri $probeUri -Method Post -Headers $headers `
        -ContentType 'application/json' -Body '{}' -UseBasicParsing -TimeoutSec 20 -ErrorAction Stop
    $status = [int]$resp.StatusCode
    $raw = [string]$resp.Content
} catch {
    $errRecord = $_
    $webResp = $errRecord.Exception.Response
    if ($null -eq $webResp) {
        Write-Host ('probe_passkey_config: FAIL - no HTTP response ({0}).' -f $errRecord.Exception.Message)
        Write-Host 'RESULT: UNVERIFIED - re-run before shipping.'
        exit 1
    }
    $status = [int]$webResp.StatusCode
    # PS 5.1 already drained the raw response stream; the error body lives on
    # the ErrorRecord. Stream read stays as a fallback for other hosts.
    if ($null -ne $errRecord.ErrorDetails) {
        $raw = [string]$errRecord.ErrorDetails.Message
    }
    if ([string]::IsNullOrWhiteSpace($raw)) {
        try {
            $stream = $webResp.GetResponseStream()
            $reader = New-Object System.IO.StreamReader -ArgumentList $stream
            $raw = $reader.ReadToEnd()
            $reader.Close()
        } catch {
            $raw = ''
        }
    }
}

# Compact markers only; the body is never dumped in full.
$errorCode = ''
$hasChallenge = $false
$rpId = ''

if (-not [string]::IsNullOrWhiteSpace($raw)) {
    try {
        $json = $raw | ConvertFrom-Json
        if ($json.error_code) {
            $errorCode = [string]$json.error_code
        } elseif ($json.code) {
            $errorCode = [string]$json.code
        }
        if ($json.challenge_id) { $hasChallenge = $true }
        if ($json.options.rpId) { $rpId = [string]$json.options.rpId }
    } catch {
        # Non-JSON body: the passkey_disabled scan below still catches it.
    }
}

$isTwoHundred = ($status -ge 200) -and ($status -lt 300)
$isDisabled = ($errorCode -eq 'passkey_disabled') -or ($raw -match 'passkey_disabled')

$marker = 'body=empty'
if ($errorCode) {
    $marker = 'error=' + $errorCode
} elseif ($hasChallenge) {
    $marker = 'challenge_id=present'
} elseif (-not [string]::IsNullOrWhiteSpace($raw)) {
    $flat = ($raw -replace '\s+', ' ').Trim()
    if ($flat.Length -gt 100) { $flat = $flat.Substring(0, 100) + '...' }
    $marker = 'body=' + $flat
}

$rpText = 'rpId=none'
if ($rpId) {
    $rpText = 'rpId=' + $rpId
}

Write-Host ('probe_passkey_config: HTTP {0} {1} {2}' -f $status, $marker, $rpText)

if ($isDisabled) {
    Write-Host 'RESULT: FAIL - passkey_disabled. Re-PATCH the auth config (enablement + rp_id + rp_origins) before shipping.'
    exit 1
}
if (-not $isTwoHundred) {
    Write-Host 'RESULT: FAIL - endpoint did not answer 2xx; cannot prove passkeys are enabled.'
    exit 1
}
if (-not $hasChallenge) {
    Write-Host 'RESULT: WARN - 2xx but no challenge_id; endpoint reachable, payload shape unexpected.'
} else {
    Write-Host 'RESULT: OK - passkey authentication endpoint is enabled.'
}
exit 0
