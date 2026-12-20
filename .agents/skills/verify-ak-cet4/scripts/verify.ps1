[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('launch', 'doctor', 'drive', 'cleanup')]
    [string] $Action,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_.-]{0,79}$')]
    [string] $RunId
)

$ErrorActionPreference = 'Stop'
$RepoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..\..'))
$AppRoot = Join-Path $RepoRoot 'apps\ak_cet4'
function Resolve-FlutterExecutable {
    if ($env:FLUTTER_BIN -and (Test-Path -LiteralPath $env:FLUTTER_BIN -PathType Leaf)) {
        return $env:FLUTTER_BIN
    }
    if ($env:FLUTTER_ROOT) {
        $candidate = Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return $candidate
        }
    }
    foreach ($name in @('flutter.bat', 'flutter')) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -and (Test-Path -LiteralPath $cmd.Source -PathType Leaf)) {
            return $cmd.Source
        }
    }
    if ($env:LOCALAPPDATA) {
        return (Join-Path $env:LOCALAPPDATA 'flutter_sdk\flutter\bin\flutter.bat')
    }
    return 'flutter'
}

$Flutter = Resolve-FlutterExecutable
$ScratchRoot = Join-Path $env:TEMP "ak-cet4-verify-$RunId"
$DataDirectory = Join-Path $ScratchRoot 'data'
$DatabasePath = Join-Path $DataDirectory 'ak_cet4.sqlite'
$ProofDirectory = Join-Path (Join-Path $env:TEMP 'ak-cet4-verify-proof') $RunId
$StateFile = Join-Path $env:TEMP "ak-cet4-verify-state-$RunId.json"
$Transcript = Join-Path $ProofDirectory 'stdout.txt'
$DriverPath = Join-Path $RepoRoot '.agents\skills\verify-ak-cet4\scripts\verify_ak_cet4_test.dart'

function Write-TranscriptLine([string] $Text) {
    Add-Content -LiteralPath $Transcript -Value $Text -Encoding UTF8
    Write-Output $Text
}

function Invoke-LoggedCommand([string] $Label, [string] $Executable, [string[]] $Arguments, [string] $WorkingDirectory) {
    Write-TranscriptLine "`r`n> $Label"
    Push-Location $WorkingDirectory
    $previousErrorActionPreference = $ErrorActionPreference
    try {
        # Windows PowerShell can turn native stderr into a terminating error when
        # the preference is Stop, even when the process exits successfully.
        # Preserve its output, but determine success exclusively from exit code.
        $ErrorActionPreference = 'Continue'
        $output = & $Executable @Arguments 2>&1
        $code = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
        Pop-Location
    }
    foreach ($line in $output) {
        $text = [string] $line
        Add-Content -LiteralPath $Transcript -Value $text -Encoding UTF8
        Write-Output $text
    }
    Add-Content -LiteralPath $Transcript -Value "[exit $code]" -Encoding UTF8
    if ($code -ne 0) {
        throw "$Label failed with exit code $code"
    }
}

function Save-RunState($State) {
    $State | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $StateFile -Encoding UTF8
}

function Load-RunState {
    if (-not (Test-Path -LiteralPath $StateFile -PathType Leaf)) {
        throw "No verification launch state for RunId '$RunId'; run launch first."
    }
    return (Get-Content -LiteralPath $StateFile -Raw | ConvertFrom-Json)
}

function Invoke-Flutter([string[]] $Arguments, [string] $Label, [string] $Mode) {
    if (-not (Test-Path -LiteralPath $Flutter -PathType Leaf)) {
        throw "Flutter executable not found: $Flutter. Set FLUTTER_BIN, FLUTTER_ROOT, add flutter to PATH, or install under %LOCALAPPDATA%\flutter_sdk."
    }
    $env:FLUTTER_STORAGE_BASE_URL = 'https://mirrors.cloud.tencent.com/flutter'
    $env:PUB_HOSTED_URL = 'https://mirrors.tuna.tsinghua.edu.cn/dart-pub'
    $env:AK_CET4_VERIFY_DB = $DatabasePath
    $env:AK_CET4_VERIFY_PROOF_DIR = $ProofDirectory
    $env:AK_CET4_VERIFY_MODE = $Mode
    Invoke-LoggedCommand $Label $Flutter $Arguments $AppRoot
}

try {
    if ($Action -eq 'launch') {
        if (Test-Path -LiteralPath $StateFile) { throw "RunId '$RunId' already has state; choose a new ID or clean the prior run." }
        if (Test-Path -LiteralPath $ScratchRoot) { throw "Scratch path already exists; refusing to reuse it: $ScratchRoot" }
        if (Test-Path -LiteralPath $ProofDirectory) { throw "Proof path already exists; refusing to overwrite it: $ProofDirectory" }
        if (-not (Test-Path -LiteralPath (Join-Path $AppRoot '.dart_tool\package_config.json'))) {
            throw 'Flutter packages are unresolved. Run flutter.bat pub get once in apps/ak_cet4 with the configured mirror environment.'
        }
        New-Item -ItemType Directory -Path $DataDirectory -Force | Out-Null
        New-Item -ItemType Directory -Path $ProofDirectory -Force | Out-Null
        New-Item -ItemType File -Path $Transcript -Force | Out-Null
        $state = [pscustomobject]@{
            RunId = $RunId
            RepoRoot = $RepoRoot
            ScratchRoot = $ScratchRoot
            DataDirectory = $DataDirectory
            DatabasePath = $DatabasePath
            ProofDirectory = $ProofDirectory
            LaunchedAt = [DateTime]::UtcNow.ToString('o')
            DoctorPassed = $false
            DrivePassed = $false
            DoctoredAt = $null
            DrivenAt = $null
        }
        Save-RunState $state
        Write-TranscriptLine "### launch [$RunId]"
        Write-TranscriptLine "scratch=$ScratchRoot"
        Write-TranscriptLine "data_dir_empty=$((@(Get-ChildItem -LiteralPath $DataDirectory -Force)).Count -eq 0)"
        Write-TranscriptLine "database_file_initially_absent=$(-not (Test-Path -LiteralPath $DatabasePath))"
        Invoke-LoggedCommand 'python tools/sync_assets.py --check' 'python' @('tools/sync_assets.py', '--check') $RepoRoot
        $index = Get-Content -LiteralPath (Join-Path $AppRoot 'assets\papers\papers_index.json') -Raw | ConvertFrom-Json
        $indexedCount = @($index).Count
        if ($indexedCount -ne 138) { throw "Expected 138 indexed papers; found $indexedCount." }
        Write-TranscriptLine "launch ready: $indexedCount real indexed paper assets; isolated app startup occurs in the drive widget test."
        exit 0
    }

    if ($Action -eq 'doctor') {
        $state = Load-RunState
        Write-TranscriptLine "### doctor [$RunId]"
        Invoke-LoggedCommand 'python tools/sync_assets.py --check' 'python' @('tools/sync_assets.py', '--check') $RepoRoot
        foreach ($font in @('PlusJakartaSans.ttf', 'Newsreader.ttf')) {
            $fontPath = Join-Path $AppRoot "assets\fonts\$font"
            if (-not (Test-Path -LiteralPath $fontPath -PathType Leaf)) { throw "Required font missing: $fontPath" }
        }
        $paperIndexPath = Join-Path $AppRoot 'assets\papers\papers_index.json'
        if (-not (Test-Path -LiteralPath $paperIndexPath -PathType Leaf)) { throw "Paper index missing: $paperIndexPath" }
        $index = Get-Content -LiteralPath $paperIndexPath -Raw | ConvertFrom-Json
        $indexedCount = @($index).Count
        if ($indexedCount -ne 138) { throw "Expected 138 indexed papers; found $indexedCount." }
        $papers = @(Get-ChildItem -LiteralPath (Join-Path $AppRoot 'assets\papers') -Filter '*.txt' -File -Recurse)
        if ($papers.Count -ne $indexedCount) { throw "Expected $indexedCount bundled paper text files to match papers_index.json; found $($papers.Count)." }
        Write-TranscriptLine "assets check: fonts=2; paper_txt=$($papers.Count); papers_index=$indexedCount"
        Invoke-Flutter @('analyze') 'flutter analyze' 'doctor'
        Invoke-Flutter @('test', '--timeout', '45s', $DriverPath, '--plain-name', 'verify-ak-cet4 doctor') 'flutter test --timeout 45s [doctor SQLite sanity]' 'doctor'
        $state.DoctorPassed = $true
        $state.DoctoredAt = [DateTime]::UtcNow.ToString('o')
        Save-RunState $state
        Write-TranscriptLine 'doctor passed: analysis clean; isolated Drift SQLite file opened and schema/defaults verified.'
        exit 0
    }

    if ($Action -eq 'drive') {
        $state = Load-RunState
        if (-not $state.DoctorPassed) { throw 'Doctor has not passed for this run. Run doctor before drive.' }
        Write-TranscriptLine "### drive [$RunId]"
        Invoke-Flutter @('test', '--timeout', '45s', $DriverPath, '--plain-name', 'verify-ak-cet4 drive') 'flutter test --timeout 45s [real app library/resume drive]' 'drive'
        foreach ($required in @('evidence.json', 'evidence.md', 'database.snapshot.sqlite')) {
            $file = Join-Path $ProofDirectory $required
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Drive completed without required proof artifact: $file" }
        }
        $state.DrivePassed = $true
        $state.DrivenAt = [DateTime]::UtcNow.ToString('o')
        Save-RunState $state
        Write-TranscriptLine "drive passed: evidence written to $ProofDirectory"
        exit 0
    }

    if ($Action -eq 'cleanup') {
        $proofExists = Test-Path -LiteralPath $ProofDirectory -PathType Container
        $state = if (Test-Path -LiteralPath $StateFile -PathType Leaf) { Load-RunState } else { $null }
        if ($state -and $state.DrivePassed) {
            foreach ($required in @('evidence.json', 'evidence.md', 'database.snapshot.sqlite')) {
                $file = Join-Path $ProofDirectory $required
                if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Cleanup requires proof artifact: $file" }
            }
        }
        if (Test-Path -LiteralPath $ScratchRoot) {
            Remove-Item -LiteralPath $ScratchRoot -Recurse -Force
        }
        if (Test-Path -LiteralPath $StateFile) {
            Remove-Item -LiteralPath $StateFile -Force
        }
        if (-not (Test-Path -LiteralPath $ProofDirectory -PathType Container)) {
            throw "Cleanup must preserve proof directory, but it is missing: $ProofDirectory"
        }
        $survivors = @(Get-ChildItem -LiteralPath $ProofDirectory -File | Select-Object -ExpandProperty Name)
        Write-Output "scratch_removed=$(-not (Test-Path -LiteralPath $ScratchRoot))"
        Write-Output "database_removed=$(-not (Test-Path -LiteralPath $DatabasePath))"
        Write-Output "proof_preserved=$proofExists"
        Write-Output "proof_files=$($survivors -join ', ')"
        if (-not $proofExists) { throw "Proof directory was not present before cleanup: $ProofDirectory" }
        exit 0
    }
}
catch {
    $message = "ERROR: $($_.Exception.Message)"
    Write-Error $message
    if (Test-Path -LiteralPath $Transcript -PathType Leaf) {
        Add-Content -LiteralPath $Transcript -Value $message -Encoding UTF8
    }
    exit 1
}
