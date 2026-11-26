<#
.SYNOPSIS
Runs the automated tests of the Shape SDF add-on (Windows, PowerShell 5.1+).

.DESCRIPTION
Copies the project to a work folder (the project folder itself is not changed),
imports it, then runs test/tests.tscn headless with a fixed 60 FPS step.

The run fails when Godot exits with a non-zero code, times out, writes no results
file (a crash or a script parse error) or the results do not report 0 failures.
Engine errors and warnings printed during the run are listed at the end.

.PARAMETER Godot
Path to the Godot 4 editor executable (the _console.exe one shows output).

.PARAMETER PhysicsEngine
3D physics engine for the run, for example "Jolt Physics" (Godot 4.4 and later).
By default the project setting is left alone (Godot Physics).

.PARAMETER Override
A file whose content is added to the work copy's override.cfg, for example to turn
GDScript warnings into errors.

.EXAMPLE
.\test\run_tests.ps1 -Godot C:\Godot\Godot_v4.7.2-stable_win64_console.exe

.EXAMPLE
.\test\run_tests.ps1 -Godot C:\Godot\Godot_v4.7.2-stable_win64_console.exe -PhysicsEngine "Jolt Physics"
#>
param(
	[Parameter(Mandatory = $true)][string]$Godot,
	[string]$PhysicsEngine = "",
	[string]$Override = "",
	[string]$Out = (Join-Path $env:TEMP "shape_sdf_tests"),
	[int]$TimeoutSeconds = 600
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$Godot = (Resolve-Path $Godot).Path
$Out = [IO.Path]::GetFullPath($Out)
$work = Join-Path $Out "project"
$results = Join-Path $Out "results.txt"

# Only remove what this script creates inside -Out.
New-Item -ItemType Directory -Force $Out | Out-Null
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
Get-ChildItem $Out -Filter "*.txt" | Where-Object { $_.Name -in @("results.txt", "import.out.txt", "import.err.txt", "tests.out.txt", "tests.err.txt") } | Remove-Item -Force
New-Item -ItemType Directory -Force $work | Out-Null

Copy-Item (Join-Path $repo "project.godot") $work
Copy-Item -Recurse (Join-Path $repo "addons") $work
Copy-Item -Recurse (Join-Path $repo "test") $work

$cfg = ""
if ($PhysicsEngine) { $cfg += "[physics]`n`n3d/physics_engine=`"$PhysicsEngine`"`n`n" }
if ($Override) { $cfg += [IO.File]::ReadAllText((Resolve-Path $Override).Path) + "`n" }
if ($cfg) {
	[IO.File]::WriteAllText((Join-Path $work "override.cfg"), $cfg, (New-Object System.Text.UTF8Encoding($false)))
}

# Runs Godot with its output in <Out>\<Name>.out.txt / .err.txt; returns the exit code,
# or -1 on timeout.
function Invoke-Godot([string[]]$GodotArgs, [string]$Name) {
	$stdout = Join-Path $Out "$Name.out.txt"
	$stderr = Join-Path $Out "$Name.err.txt"
	$p = Start-Process -FilePath $Godot -ArgumentList $GodotArgs -NoNewWindow -PassThru `
		-RedirectStandardOutput $stdout -RedirectStandardError $stderr
	$null = $p.Handle  # Needed for ExitCode to be filled in on PowerShell 5.1.
	if (-not $p.WaitForExit($TimeoutSeconds * 1000)) {
		$p.Kill()
		return -1
	}
	return $p.ExitCode
}

$q = '"' + $work + '"'
Write-Host "== Godot: $Godot"
if ($PhysicsEngine) { Write-Host "== 3D physics engine: $PhysicsEngine" }
if ($Override) { Write-Host "== override: $Override" }

Write-Host "== import"
$code = Invoke-Godot @("--headless", "--path", $q, "--import") "import"
# Godot 4.2 returns 1 from --import even when the import worked, so only report it;
# the test run below fails if the project really did not import.
if ($code -ne 0) { Write-Host "note: --import returned $code" }

Write-Host "== tests"
$env:SDF_OUT = $results
try {
	$code = Invoke-Godot @("--headless", "--fixed-fps", "60", "--path", $q, "res://test/tests.tscn") "tests"
} finally {
	Remove-Item Env:SDF_OUT -ErrorAction SilentlyContinue
}

$failed = $false
if (Test-Path $results) {
	$text = [IO.File]::ReadAllText($results)
	Write-Host $text.TrimEnd()
	if ($text -notmatch "(?m)^RESULT: \d+ checks, 0 failures\s*$") { $failed = $true }
} else {
	Write-Host "FAIL  no results file (the run crashed, or a script did not parse)"
	$failed = $true
}
if ($code -ne 0) {
	Write-Host "FAIL  Godot exit code $code$(if ($code -eq -1) { ' (timed out)' })"
	$failed = $true
}

# List engine errors and warnings from both runs, so nothing hides behind a pass.
$messages = @()
foreach ($name in @("import", "tests")) {
	foreach ($stream in @("out", "err")) {
		$file = Join-Path $Out "$name.$stream.txt"
		if (Test-Path $file) {
			$messages += Get-Content $file | Where-Object { $_ -match "ERROR|WARNING" } | ForEach-Object { "[$name] $_" }
		}
	}
}
Write-Host ""
if ($messages.Count -gt 0) {
	Write-Host "Engine messages ($($messages.Count)):"
	$messages | Select-Object -First 40 | ForEach-Object { Write-Host "  $_" }
} else {
	Write-Host "Engine messages: none"
}
Write-Host "Logs: $Out"
if ($failed) {
	Write-Host "FAILED"
	exit 1
}
Write-Host "ALL PASSED"
