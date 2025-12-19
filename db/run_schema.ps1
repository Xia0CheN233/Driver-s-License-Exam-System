# PowerShell helper to run the MySQL schema script
# Usage: .\run_schema.ps1 -User root -Password (Read-Host -AsSecureString)
param(
  [string]$User = 'root',
  [string]$Password = '',
  [string]$Host = '127.0.0.1',
  [int]$Port = 3306,
  [string]$ScriptPath = 'db/schema.sql'
)

if (-not (Get-Command mysql -ErrorAction SilentlyContinue)) {
  Write-Error "MySQL client 'mysql' not found in PATH. Please install MySQL client or add it to PATH."
  exit 1
}

# If password not provided, prompt securely
if ([string]::IsNullOrEmpty($Password)) {
  $pw = Read-Host -AsSecureString "MySQL password for user $User"
  $pwdPlain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($pw))
} else {
  $pwdPlain = $Password
}

$cmd = "mysql -h $Host -P $Port -u $User -p$pwdPlain < `"$ScriptPath`""
Write-Host "Executing: $cmd"
# Execute
Invoke-Expression $cmd

if ($LASTEXITCODE -eq 0) {
  Write-Host "Schema executed successfully."
} else {
  Write-Error "Schema execution failed with exit code $LASTEXITCODE."
}
