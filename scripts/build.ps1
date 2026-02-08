# Build Helper Script for Windows
# Workaround for Windows file locking issues during cargo build

Write-Host "🔧 VaultX Build Helper" -ForegroundColor Cyan
Write-Host "=======================" -ForegroundColor Cyan
Write-Host ""
Write-Host "This script helps resolve Windows file locking issues during build." -ForegroundColor Yellow
Write-Host ""

$buildChoice = Read-Host "Choose build method:`n  1. Single-threaded build (slower but safer)`n  2. Clean + normal build`n  3. Stellar CLI build only`nEnter choice (1-3)"

Set-Location -Path "contract"

switch ($buildChoice) {
    "1" {
        Write-Host "📦 Building with single thread..." -ForegroundColor Yellow
        $env:CARGO_BUILD_JOBS = "1"
        stellar contract build
    }
    "2" {
        Write-Host "🧹 Cleaning build artifacts..." -ForegroundColor Yellow
        cargo clean
        Write-Host "📦 Building..." -ForegroundColor Yellow
        stellar contract build
    }
    "3" {
        Write-Host "📦 Building with Stellar CLI..." -ForegroundColor Yellow
        stellar contract build
    }
    default {
        Write-Host "❌ Invalid choice" -ForegroundColor Red
        exit 1
    }
}

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "✅ Build successful!" -ForegroundColor Green
    Write-Host ""
    
    $wasmPath = "target\wasm32v1-none\release\pockforge_contract.wasm"
    
    if (Test-Path $wasmPath) {
        $size = (Get-Item $wasmPath).Length
        $sizeKB = [math]::Round($size / 1KB, 2)
        Write-Host "📦 WASM file: $wasmPath" -ForegroundColor Cyan
        Write-Host "   Size: $sizeKB KB" -ForegroundColor Gray
    }
    
    Write-Host ""
    Write-Host "📋 Next steps:" -ForegroundColor Yellow
    Write-Host "   cd .." -ForegroundColor White
    Write-Host "   .\scripts\deploy.ps1" -ForegroundColor White
}
else {
    Write-Host ""
    Write-Host "❌ Build failed!" -ForegroundColor Red
    Write-Host ""
    Write-Host "💡 Troubleshooting:" -ForegroundColor Yellow
    Write-Host "   - Close VS Code, browsers, and other programs" -ForegroundColor White
    Write-Host "   - Run: cargo clean" -ForegroundColor White
    Write-Host "   - Try again with option 1 (single-threaded)" -ForegroundColor White
}

Set-Location -Path ".."
