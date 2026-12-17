# Exercise the setup helper with an isolated, synthetic config on a disposable runner.
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'CI only' }
$configFile = 'android/app/google-services.json'
if (Test-Path -LiteralPath $configFile) { throw 'Expected a clean checkout' }

function firebase {
    if ($args[0] -ne 'apps:sdkconfig' -or $args[1] -ne 'ANDROID' -or
        $args[3] -ne '--project' -or $args[4] -ne 'mealbox-e52f1' -or $args[-2] -ne '--out') {
        throw 'Unexpected Firebase CLI invocation'
    }
    @{
        project_info = @{project_id = $args[4]}
        client = @(@{
            client_info = @{
                mobilesdk_app_id = $args[2]
                android_client_info = @{package_name = 'com.example.mealbox'}
            }
            api_key = @(@{current_key = 'fixture-only'})
        })
    } | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $args[-1]
}

try {
    & ./tool/start-phone-test.ps1 -PrepareOnly
    if (!(Test-Path -LiteralPath $configFile)) { throw 'Missing local config' }
    & ./tool/start-phone-test.ps1 -PrepareOnly
    $wrongProject = '{"project_info":{"project_id":"other"}}'
    Set-Content -LiteralPath $configFile -Value $wrongProject
    try {
        & ./tool/start-phone-test.ps1 -PrepareOnly
        throw 'Unrelated config accepted'
    } catch {
        if ($_.Exception.Message -notlike 'Expected the registered*') { throw }
    }
    if ((Get-Content -LiteralPath $configFile -Raw).Trim() -ne $wrongProject) {
        throw 'Unrelated config replaced'
    }
} finally {
    if (Test-Path -LiteralPath $configFile) { Remove-Item -LiteralPath $configFile }
}
