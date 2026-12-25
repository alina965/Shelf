# Create .env next to this script. Preserve existing credentials.
$ErrorActionPreference = 'Stop'
$envPath = Join-Path $PSScriptRoot '.env'
$templatePath = Join-Path $PSScriptRoot '.env.example'

$updating = Test-Path -LiteralPath $envPath
if ($updating) {
    $existing = [System.IO.File]::ReadAllLines($envPath)
    $serviceKeys = @('CATALOG_USER_TOKEN', 'COLLECTION_USER_TOKEN', 'COLLECTION_CATALOG_TOKEN', 'CATALOG_COLLECTION_TOKEN')
    $lines = @(foreach ($key in $serviceKeys) {
        if (-not ($existing -cmatch ("^[ `t]*(?:export[ `t]+)?${key}[ `t]*="))) {
            "$key="
        }
    })
    if ($lines.Count -eq 0) {
        Write-Output 'Keeping the existing .env'
        return
    }
}
else {
    $lines = [System.IO.File]::ReadAllLines($templatePath)
}

$random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try {
    $bytes = New-Object byte[] 32
    for ($index = 0; $index -lt $lines.Length; $index++) {
        $line = $lines[$index]
        if ($line -ceq 'MESSAGING_DB_PASSWORD=') {
            continue
        }
        if ($line -cmatch '^(?:POSTGRES_PASSWORD|USER_JWT_SECRET|[A-Z_][A-Z0-9_]*(?:_DB_PASSWORD|_TOKEN))=$') {
            $random.GetBytes($bytes)
            $lines[$index] = $line + [System.BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
        }
    }
}
finally {
    $random.Dispose()
}

$text = ($lines -join "`n") + "`n"
$mode = [System.IO.FileMode]::CreateNew
if ($updating) {
    $text = "`n" + $text
    $mode = [System.IO.FileMode]::Append
}
$content = [System.Text.Encoding]::UTF8.GetBytes($text)
try {
    $output = [System.IO.File]::Open($envPath, $mode, [System.IO.FileAccess]::Write)
}
catch [System.IO.IOException] {
    if (-not $updating -and (Test-Path -LiteralPath $envPath -PathType Leaf)) {
        Write-Output 'Keeping the existing .env'
        return
    }
    throw
}
try {
    $output.Write($content, 0, $content.Length)
}
finally {
    $output.Dispose()
}

if ($updating) {
    Write-Output 'Added missing service tokens to .env'
}
else {
    Write-Output 'Created .env'
}
