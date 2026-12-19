# Create .env next to this script. Preserve existing credentials.
$ErrorActionPreference = 'Stop'
$envPath = Join-Path $PSScriptRoot '.env'
$templatePath = Join-Path $PSScriptRoot '.env.example'

if (Test-Path -LiteralPath $envPath) {
    Write-Output 'Keeping the existing .env'
    return
}

$lines = [System.IO.File]::ReadAllLines($templatePath)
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

$content = [System.Text.Encoding]::UTF8.GetBytes(($lines -join "`n") + "`n")
try {
    $output = [System.IO.File]::Open($envPath, [System.IO.FileMode]::CreateNew)
}
catch [System.IO.IOException] {
    if (Test-Path -LiteralPath $envPath -PathType Leaf) {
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

Write-Output 'Created .env'
