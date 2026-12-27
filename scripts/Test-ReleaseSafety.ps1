[CmdletBinding()]
param(
    [string[]] $ArtifactPaths = @(),
    [switch] $CheckRepositoryPolicy
)

$ErrorActionPreference = "Stop"
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$violations = [System.Collections.Generic.List[string]]::new()
$latin1 = [System.Text.Encoding]::GetEncoding(28591)

function Get-RepositoryRelativePath([string] $Path) {
    return $Path.Substring($repositoryRoot.Length).TrimStart([char[]]@([char]92, [char]47))
}

function Get-GitPaths([string] $Selection) {
    # Direkt über .NET statt "& git": PowerShell zerlegt die Ausgabe sonst in Zeilen und verändert
    # Pfade mit Wagenrücklauf. Bei -z schreibt Git die Pfade ohne Quoting.
    $start = [System.Diagnostics.ProcessStartInfo]::new("git", "ls-files -z $Selection")
    $start.WorkingDirectory = $repositoryRoot
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $process = [System.Diagnostics.Process]::Start($start)
    $bytes = [System.IO.MemoryStream]::new()
    $process.StandardOutput.BaseStream.CopyTo($bytes)
    $process.WaitForExit()
    if ($process.ExitCode -ne 0) {
        throw "git ls-files failed with exit code $($process.ExitCode); repository policy was not checked."
    }

    # Latin-1 bildet jedes Byte auf genau ein Zeichen ab, die Pfade bleiben also unverändert.
    return $latin1.GetString($bytes.ToArray()) -split "`0" | Where-Object { $_ }
}

function Get-RepositoryFiles([string[]] $Extensions) {
    $strictUtf8 = [System.Text.UTF8Encoding]::new($false, $true)

    # Gelöschte, noch im Index stehende Dateien fehlen im Arbeitsverzeichnis. HashSet vergleicht
    # genau; -in unterschiede Groß- und Kleinschreibung nicht.
    $deleted = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($path in Get-GitPaths "--deleted") {
        [void] $deleted.Add($path)
    }

    foreach ($path in Get-GitPaths "--cached --others --exclude-standard") {
        if ([System.IO.Path]::GetExtension($path) -notin $Extensions -or $deleted.Contains($path)) {
            continue
        }

        # Ungültiges UTF-8 bricht die Prüfung ab, statt die Datei zu übergehen.
        $relative = $strictUtf8.GetString($latin1.GetBytes($path))
        # [System.IO.File] statt Test-Path, weil PowerShell einen Backslash im Dateinamen auch
        # unter Linux als Trenner liest.
        if ([System.IO.File]::Exists([System.IO.Path]::Combine($repositoryRoot, $relative))) {
            $relative
        }
    }
}

function Add-Matches {
    param(
        [Parameter(Mandatory)] [string] $Path,
        [Parameter(Mandatory)] [string] $Pattern,
        [Parameter(Mandatory)] [string] $Label
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        $violations.Add("Missing release artifact path: $Path")
        return
    }

    Get-ChildItem -LiteralPath $Path -Recurse -File | Where-Object {
        $_.Length -le 10MB -and $_.Extension -notin @(".dll", ".pdb", ".so", ".png", ".jpg", ".jpeg", ".webp", ".woff2")
    } | ForEach-Object {
        $match = Select-String -LiteralPath $_.FullName -Pattern $Pattern -AllMatches -ErrorAction SilentlyContinue
        if ($match) {
            $relative = Get-RepositoryRelativePath $_.FullName
            $violations.Add("$Label in $relative")
        }
    }
}

foreach ($artifactPath in ($ArtifactPaths | ForEach-Object { $_ -split ',' })) {
    $resolved = if ([System.IO.Path]::IsPathRooted($artifactPath)) {
        $artifactPath
    } else {
        Join-Path $repositoryRoot $artifactPath
    }
    Add-Matches -Path $resolved -Pattern 'sk-(?:proj-|svcacct-)?[A-Za-z0-9_]{32,}' -Label "Possible OpenAI secret"
    Add-Matches -Path $resolved -Pattern '(?i)(password|apikey|api_key|secret)\s*[=:]\s*["''][^"''$\r\n]{8,}["'']|Password=[A-Za-z0-9+/=_-]{16,};' -Label "Possible embedded credential"
    Add-Matches -Path $resolved -Pattern '(?i)(athlete|first-private|second-private)@?example\.test|Correct-horse|secret-test-key' -Label "Test identity or fixture"
}

if ($CheckRepositoryPolicy) {
    foreach ($relative in Get-RepositoryFiles @(".csproj", ".props", ".json", ".lock")) {
        $content = [System.IO.File]::ReadAllText([System.IO.Path]::Combine($repositoryRoot, $relative))
        if ($content -match '(?i)pgvector|ragflow|langchain') {
            $violations.Add("Forbidden MVP RAG/vector dependency in $relative")
        }
    }

    foreach ($relative in Get-RepositoryFiles @(".gif", ".jpg", ".jpeg", ".mp4", ".webm", ".mov")) {
        $violations.Add("Unapproved exercise/media asset in $relative")
    }

    $productionSources = Get-ChildItem -LiteralPath (Join-Path $repositoryRoot "src") -Recurse -Filter "*.cs" -File
    foreach ($file in $productionSources) {
        $source = Get-Content -LiteralPath $file.FullName -Raw
        $loggingCalls = [regex]::Matches(
            $source,
            'logger\.Log(?:Trace|Debug|Information|Warning|Error|Critical)\s*\((?s:.*?)\);',
            [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        foreach ($call in $loggingCalls) {
            if ($call.Value -match '(?i)\b(question|prompt|facts?|email|password|apiKey|weightKg|caloriesKcal)\b') {
                $relative = Get-RepositoryRelativePath $file.FullName
                $violations.Add("Potential personal or secret value in production log call in $relative")
            }
        }
    }
}

if ($violations.Count -gt 0) {
    $violations | Sort-Object -Unique | ForEach-Object { Write-Error $_ }
    throw "Release safety verification failed with $($violations.Count) finding(s)."
}

Write-Host "Release safety verification passed."
