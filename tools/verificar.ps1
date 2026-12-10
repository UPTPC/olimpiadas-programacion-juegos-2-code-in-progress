# Verifica la importación y las suites con el mismo entorno en escritorio y CI.
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $Godot,

    [string] $Logs = (Join-Path ([IO.Path]::GetTempPath()) ('tristia-verificacion-' + [guid]::NewGuid())),

    [string] $Baseline,

    [string] $ProjectRoot = (Split-Path $PSScriptRoot -Parent)
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath $ProjectRoot).ProviderPath
$engine = (Resolve-Path -LiteralPath $Godot).ProviderPath
if (!(Test-Path -LiteralPath (Join-Path $project 'project.godot') -PathType Leaf)) {
    throw 'La carpeta indicada debe contener project.godot.'
}

$null = New-Item -ItemType Directory -Path $Logs -Force
$logFolder = (Resolve-Path -LiteralPath $Logs).ProviderPath

function Test-Godot {
    param([string] $Case, [string[]] $Options)

    $log = Join-Path $logFolder ($Case + '.log')
    $consoleLog = Join-Path $logFolder ($Case + '-consola.log')
    $start = [Diagnostics.ProcessStartInfo]::new($engine)
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.WorkingDirectory = $project
    foreach ($argument in (@('--headless', '--path', $project, '--log-file', $log) + $Options)) {
        $start.ArgumentList.Add($argument)
    }

    $process = [Diagnostics.Process]::Start($start)
    try {
        $standard = $process.StandardOutput.ReadToEndAsync()
        $diagnostics = $process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit(120000)) {
            $process.Kill($true)
            throw "Godot excedió el tiempo de espera en $Case. Registro en $log"
        }
        if (!(Test-Path -LiteralPath $log -PathType Leaf)) {
            throw "Godot no produjo un registro en $Case."
        }
        # El motor puede emitir errores de cierre por consola tras cerrar su archivo de registro.
        $console = $standard.GetAwaiter().GetResult() + "`n" + $diagnostics.GetAwaiter().GetResult()
        Set-Content -LiteralPath $consoleLog -Value $console -Encoding utf8
        $errorPattern = '^(?:\x1b\[[0-9;]*m)*(?:(?:SCRIPT )?ERROR:|WARNING: \d+ ObjectDB instances were leaked)'
        $issues = Select-String -LiteralPath @($log, $consoleLog) -Pattern $errorPattern -Quiet
        if ($process.ExitCode -ne 0 -or $issues) {
            Get-Content -LiteralPath $consoleLog -Tail 60
            throw "Falló $Case. Registros en $logFolder"
        }
        Write-Output "OK $Case"
    } finally {
        $process.Dispose()
    }
}

# Godot abre su carpeta de usuario al cargar el editor. Aislamos los ajustes de las pruebas.
$previousAppData = $env:APPDATA
$previousLocalAppData = $env:LOCALAPPDATA
$profilePath = Join-Path $logFolder ('perfil-' + [guid]::NewGuid())
$null = New-Item -ItemType Directory -Path (Join-Path $profilePath 'Godot/app_userdata/Deversoria-Tristia') -Force
try {
    $env:APPDATA = $profilePath
    $env:LOCALAPPDATA = $profilePath
    Test-Godot -Case 'importacion' -Options @('--editor', '--import')
    $suites = @('campaign', 'project', 'world', 'threat', 'film', 'exploration', 'stalking_gameplay', 'ui_techflow')
    foreach ($suite in $suites) {
        Test-Godot -Case $suite -Options @('--script', "res://tests/${suite}_test.gd")
    }
    if ($Baseline) {
        $reference = (Resolve-Path -LiteralPath $Baseline).ProviderPath
        Test-Godot -Case 'navegacion' -Options @('--script', 'res://tools/medir-navegacion.gd', '--', $reference)
    }
} finally {
    $env:APPDATA = $previousAppData
    $env:LOCALAPPDATA = $previousLocalAppData
}
