$ErrorActionPreference = 'Stop'
$envPath = Join-Path (Split-Path $PSScriptRoot -Parent) '.env'

if (Test-Path -LiteralPath $envPath) {
    Write-Output 'The existing .env was kept.'
    exit 0
}

function New-LocalSecret {
    $bytes = New-Object byte[] 32
    $generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $generator.GetBytes($bytes)
        return 'Uy9_' + [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
    }
    finally {
        $generator.Dispose()
    }
}

$lines = @(
    'MSSQL_SA_PASSWORD=' + (New-LocalSecret)
    'UNIYOUTH_DB_APP_PASSWORD=' + (New-LocalSecret)
    'UNIYOUTH_JWT_KEY=' + (New-LocalSecret)
    'UNIYOUTH_DEMO_ADMIN_PASSWORD=' + (New-LocalSecret)
    'UNIYOUTH_DEMO_MEMBER_PASSWORD=' + (New-LocalSecret)
)
$file = [System.IO.File]::Open($envPath, [System.IO.FileMode]::CreateNew)
try {
    $writer = [System.IO.StreamWriter]::new($file)
    try {
        $lines | ForEach-Object { $writer.WriteLine($_) }
    }
    finally {
        $writer.Dispose()
    }
}
finally {
    $file.Dispose()
}
Write-Output 'Created .env with unique credentials for the local Docker stack.'
