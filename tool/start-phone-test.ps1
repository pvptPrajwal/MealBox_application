# Run from PowerShell with Flutter, Android tooling, Git and Firebase CLI on PATH.
[CmdletBinding()]
param([switch]$PrepareOnly)

$ErrorActionPreference = 'Stop'
$project = 'mealbox-e52f1'
$appId = '1:320588138746:android:5eb8ae74b77351e3b9a143'
$packageName = 'com.example.mealbox'

function Confirm-MealBoxAndroidConfig([string]$FilePath) {
    try {
        $config = Get-Content -LiteralPath $FilePath -Raw | ConvertFrom-Json
    } catch {
        throw 'Cannot read the Firebase Android configuration. Check the JSON file.'
    }
    $matchesApp = @($config.client | Where-Object {
        $_.client_info.mobilesdk_app_id -ceq $appId -and
        $_.client_info.android_client_info.package_name -ceq $packageName -and
        $_.api_key.current_key
    })
    if ($config.project_info.project_id -cne $project -or $matchesApp.Count -ne 1) {
        throw "Expected the registered $packageName Android app in $project. No config was replaced."
    }
}

Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    $file = 'android/app/google-services.json'
    & git check-ignore --quiet -- $file
    if ($LASTEXITCODE -ne 0) { throw 'The Android config must be untracked and ignored by Git.' }
    if (Test-Path -LiteralPath $file) {
        Confirm-MealBoxAndroidConfig $file
    } else {
        $tempFile = Join-Path ([IO.Path]::GetTempPath()) ("mealbox-" + [guid]::NewGuid() + ".json")
        try {
            & firebase apps:sdkconfig ANDROID $appId --project $project --non-interactive --out $tempFile | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Run firebase login with access to $project and retry." }
            Confirm-MealBoxAndroidConfig $tempFile
            [IO.File]::Copy($tempFile, (Join-Path $PWD.Path $file), $false)
        } finally {
            if (Test-Path -LiteralPath $tempFile) { Remove-Item -LiteralPath $tempFile }
        }
    }
    Write-Host "Android config verified for $project and $packageName."
    if ($PrepareOnly) { return }
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency setup failed.' }
    & flutter run --debug --dart-define=MEALBOX_MODE=phoneTest
    if ($LASTEXITCODE -ne 0) { throw 'Start an Android emulator, check flutter doctor and retry.' }
} finally {
    Pop-Location
}
