param(
    [Parameter(Mandatory = $true)]
    [string]$FilePath
)

if (-not (Test-Path -LiteralPath $FilePath)) {
    Write-Error "No existe el archivo: $FilePath"
    exit 1
}

$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $FilePath).Hash.ToLower()
$size = (Get-Item -LiteralPath $FilePath).Length

Write-Output "Archivo: $FilePath"
Write-Output "download_size / install_size: $size"
Write-Output "sha256: $hash"
