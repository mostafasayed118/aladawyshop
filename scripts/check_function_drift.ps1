# scripts/check_function_drift.ps1 — TASK 19 drift gate (audit #2 #4).
#
# WHY: TASK 18 proved the worst case — migration 20260930120000 carried a
# WRONG push_create_quote body while live was fixed out-of-band. This gate
# makes repo the single truth: for each protected RPC declared in
# supabase/functions/_sql/canonical/, the NEWEST migration definition
# (filename order = apply order, "last CREATE OR REPLACE wins") must contain
# every invariant marker listed in the canonical file (-- INVARIANT: lines).
#
# Exit 0 = all newest definitions keep their invariants (or none exist).
# Exit 1 = drift: prints newest-file:line + the missing invariant.
# Wire-in: `melos run check:sql` — DoD for any migration touching a
# protected RPC (AGENTS.md §6 single-writer rule).
#
# PS 5.1 compatible (no PS7-only syntax).

param(
    # Repo root containing supabase/migrations + supabase/functions/_sql/canonical.
    # Defaults to the parent of this script's directory (the workspace root).
    [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

$canonicalDir  = Join-Path $RepoRoot 'supabase\functions\_sql\canonical'
$migrationsDir = Join-Path $RepoRoot 'supabase\migrations'

if (-not (Test-Path -LiteralPath $canonicalDir)) {
    Write-Host "check:sql FAILED — canonical dir not found: $canonicalDir"
    exit 1
}
if (-not (Test-Path -LiteralPath $migrationsDir)) {
    Write-Host "check:sql FAILED — migrations dir not found: $migrationsDir"
    exit 1
}

$canonicalFiles = @(Get-ChildItem -LiteralPath $canonicalDir -Filter '*.sql' | Sort-Object Name)
if ($canonicalFiles.Count -eq 0) {
    Write-Host "check:sql FAILED — no canonical files in $canonicalDir"
    exit 1
}

$migrationFiles = @(Get-ChildItem -LiteralPath $migrationsDir -Filter '*.sql' | Sort-Object Name)
$failures = @()
$checked  = @()

foreach ($canon in $canonicalFiles) {
    $fn = $canon.BaseName   # e.g. push_create_quote / rl_hit

    # Invariant markers = the canonical file's `-- INVARIANT:` lines.
    $markers = @()
    foreach ($line in (Get-Content -LiteralPath $canon.FullName)) {
        if ($line -match '^--\s*INVARIANT:\s*(.+?)\s*$') {
            $markers += $Matches[1]
        }
    }
    if ($markers.Count -eq 0) {
        Write-Warning "check:sql — $($canon.Name) declares no INVARIANT markers; skipped"
        continue
    }

    # Every migration that (re)defines this function, in filename order.
    $defPattern = "(?i)create\s+or\s+replace\s+function\s+(public\.)?$fn\b"
    $defs = @($migrationFiles | Where-Object {
        (Get-Content -LiteralPath $_.FullName -Raw) -match $defPattern
    })

    if ($defs.Count -eq 0) {
        Write-Warning "check:sql — $fn is not defined in any migration; nothing to gate (fresh replays get it from nowhere!)"
        continue
    }

    # Last CREATE OR REPLACE wins — only the NEWEST definition is live-shaped.
    $newest = $defs[$defs.Count - 1]
    $newestText  = Get-Content -LiteralPath $newest.FullName -Raw
    $newestLines = @(Get-Content -LiteralPath $newest.FullName)

    $defLine = 0
    for ($i = 0; $i -lt $newestLines.Count; $i++) {
        if ($newestLines[$i] -match $defPattern) { $defLine = $i + 1; break }
    }

    $missing = @($markers | Where-Object {
        $newestText.IndexOf($_, [System.StringComparison]::OrdinalIgnoreCase) -lt 0
    })

    if ($missing.Count -gt 0) {
        foreach ($m in $missing) {
            $failures += ("DRIFT: {0} — newest definition {1}:{2} is missing invariant '{3}' (canonical: {4})" -f `
                $fn, $newest.Name, $defLine, $m, $canon.Name)
        }
    } else {
        $checked += ("  OK  {0}  <-  {1}:{2}  ({3} invariant(s))" -f $fn, $newest.Name, $defLine, $markers.Count)
    }
}

if ($failures.Count -gt 0) {
    Write-Host 'check:sql FAILED — protected function drift detected:'
    $failures | ForEach-Object { Write-Host "  $_" }
    Write-Host 'Fix the newest migration definition (or add a newer one) to restore the canonical invariants.'
    exit 1
}

Write-Host 'check:sql OK — newest definitions keep all canonical invariants:'
$checked | ForEach-Object { Write-Host $_ }
exit 0
