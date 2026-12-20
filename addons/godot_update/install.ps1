# Windows PowerShell 5.1. The editor must stay open until READY is logged.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Archive,
    [Parameter(Mandatory)][string]$Sha256,
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][string]$Edition,
    [Parameter(Mandatory)][string]$Project,
    [Parameter(Mandatory)][int]$EditorPid,
    [Parameter(Mandatory)][string]$Log,
    [switch]$PrepareOnly,
    [string]$InstallRoot = (Join-Path $env:LOCALAPPDATA 'GodotUpdate\versions')
)

$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false)
function Write-Status([string]$Message) {
    [IO.File]::AppendAllText($Log, "$Message`n", $encoding)
}

function Assert-Active {
    if ([IO.File]::Exists("$Log.cancel")) { throw 'Relance annulée.' }
}

function Expand-Editor([string]$Folder) {
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    # Hash and extract from the same locked file, even when the cache is shared.
    $stream = [IO.File]::OpenRead($Archive)
    try {
        $algorithm = [Security.Cryptography.SHA256]::Create()
        try { $digest = [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '') }
        finally { $algorithm.Dispose() }
        if ($digest -ne $Sha256) {
            throw 'Empreinte SHA-256 incorrecte.'
        }
        $stream.Position = 0
        $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Read)
        try {
            [long]$remaining = 2GB
            if ($zip.Entries.Count -gt 10000) { throw 'Trop de fichiers.' }
            foreach ($entry in $zip.Entries) {
                $name = $entry.FullName
                $remaining -= $entry.Length
                if ($remaining -lt 0) { throw 'Archive trop volumineuse.' }
                if ($name -notmatch '^[a-zA-Z0-9_+./ -]+$' -or
                    $name -match '(^/|//|[. ](/|$)|(^|/)(CON|PRN|AUX|NUL|COM\d|LPT\d)([./]|$))') {
                    throw "Chemin ZIP invalide : $name"
                }
                $target = [IO.Path]::GetFullPath([IO.Path]::Combine($Folder, $name))
                if (!$target.StartsWith($Folder + '\', [StringComparison]::OrdinalIgnoreCase)) {
                    throw 'Chemin hors du dossier.'
                }
                if ($name.EndsWith('/')) { continue }
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $target, $false)
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
}

function Test-Editor([string]$Binary) {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $Binary
    $info.WorkingDirectory = [IO.Path]::GetDirectoryName($Binary)
    $info.Arguments = '--version'
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true
    $info.CreateNoWindow = $true
    $probe = [Diagnostics.Process]::Start($info)
    try {
        $outputTask = $probe.StandardOutput.ReadToEndAsync()
        if (!$probe.WaitForExit(20000)) {
            $probe.Kill()
            throw 'Délai de vérification dépassé.'
        }
        $actual = $outputTask.Result.Trim()
        $expected = $Version.Replace('-', '.')
        if ($Edition -eq 'mono') { $expected += '.mono' }
        if ($probe.ExitCode -ne 0 -or !$actual.StartsWith("$expected.official.")) {
            throw "Version inattendue : $actual"
        }
    } finally { $probe.Dispose() }
}

$stage = $null
try {
    [IO.File]::WriteAllText($Log, "PREPARING`n", $encoding)
    if ($Version -cnotmatch '^\d+\.\d+(\.\d+)?-stable$' -or
        $Edition -cnotin @('standard', 'mono') -or $Sha256 -notmatch '^[a-f0-9]{64}$') {
        throw 'Paramètres de version invalides.'
    }
    $Project = [IO.Path]::GetFullPath($Project)
    if (!$PrepareOnly -and ![IO.File]::Exists([IO.Path]::Combine($Project, 'project.godot'))) {
        throw 'Projet Godot introuvable.'
    }
    if (!$PrepareOnly) {
        $editor = [Diagnostics.Process]::GetProcessById($EditorPid)
        [void]$editor.Handle
    }
    $relative = "Godot_v${Version}_win64.exe"
    if ($Edition -eq 'mono') {
        $base = "Godot_v${Version}_mono_win64"
        $relative = "$base\$base.exe"
    }
    $root = [IO.Directory]::CreateDirectory($InstallRoot).FullName
    $id = [Guid]::NewGuid().ToString('N')
    $stage = [IO.Path]::Combine($root, ".stage-$id")
    [void][IO.Directory]::CreateDirectory($stage)
    Expand-Editor $stage
    Assert-Active
    if (![IO.File]::Exists([IO.Path]::Combine($stage, $relative))) {
        throw "Exécutable absent de l'archive : $relative"
    }

    # Publish atomically without overwriting an existing installation.
    $dest = [IO.Path]::Combine($root, "$Version-$Edition-$($id.Substring(0,8))")
    [IO.Directory]::Move($stage, $dest)
    $stage = $null
    $exe = [IO.Path]::Combine($dest, $relative)
    Test-Editor $exe
    Assert-Active
    Write-Status "READY $exe"
    if (!$PrepareOnly) {
        # Ask the real editor window to close. Godot retains its save/cancel dialog.
        Start-Sleep -Milliseconds 500
        Assert-Active
        $editor.Refresh()
        if (!$editor.HasExited -and !$editor.CloseMainWindow()) {
            throw 'Impossible de demander la fermeture de Godot.'
        }
        $watch = [Diagnostics.Stopwatch]::StartNew()
        while (!$editor.WaitForExit(250)) {
            Assert-Active
            if ($watch.Elapsed.TotalSeconds -ge 120) { throw 'Fermeture annulée ou trop longue. Relance abandonnée.' }
        }
        Assert-Active
        $projectFile = [IO.Path]::Combine($Project, 'project.godot')
        $child = Start-Process -FilePath $exe -WorkingDirectory $Project -ArgumentList @('--editor', ('"' + $projectFile + '"')) -PassThru
        if ($child.WaitForExit(3000)) { throw "Échec de la relance. Ouvrez manuellement $exe" }
        Write-Status "STARTED $($child.Id)"
    }
} catch {
    Write-Status "ERROR $($_.Exception.Message)"
    exit 1
} finally {
    if ($stage -and [IO.Directory]::Exists($stage) -and
        [IO.Path]::GetDirectoryName($stage) -eq $root -and
        [IO.Path]::GetFileName($stage) -eq ".stage-$id") {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}



