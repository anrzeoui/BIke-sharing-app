# Run from this project folder after Flutter and Firebase setup.
#   ./run-android.ps1                              # native Firebase config
#   ./run-android.ps1 -Config config/emulator.json # local Firebase emulators
#   ./run-android.ps1 -Config config/prod.json -Release
param(
    [string]$Config = '',
    [switch]$Release
)
$ErrorActionPreference = 'Stop'
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw 'Flutter SDK-г PATH-д нэмнэ үү.'
}
Push-Location $PSScriptRoot
try {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get амжилтгүй.' }
    $runArgs = @('run')
    if ($Release) { $runArgs += '--release' }
    if ($Config) {
        if (-not (Test-Path $Config)) { throw "Тохиргооны файл олдсонгүй: $Config" }
        $runArgs += "--dart-define-from-file=$Config"
    } else {
        if ($env:USE_FIREBASE_EMULATOR -eq 'true') {
            $runArgs += '--dart-define=USE_FIREBASE_EMULATOR=true'
        }
        if ($env:STRIPE_PUBLISHABLE_KEY) {
            $runArgs += "--dart-define=STRIPE_PUBLISHABLE_KEY=$env:STRIPE_PUBLISHABLE_KEY"
        }
    }
    flutter @runArgs
    if ($LASTEXITCODE -ne 0) { throw 'flutter run амжилтгүй.' }
} finally {
    Pop-Location
}
