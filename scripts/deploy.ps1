# VaultX Contract Deployment Script for Windows
# Deploys the PockForge contract to Stellar Testnet

Write-Host "🚀 VaultX Contract Deployment Script" -ForegroundColor Cyan
Write-Host "======================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Build the contract
Write-Host "📦 Building contract..." -ForegroundColor Yellow
Set-Location -Path "contract"

# Use single-threaded build to avoid Windows file locking issues
$env:CARGO_BUILD_JOBS = "1"
stellar contract build

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Build failed. Try closing other programs and running again." -ForegroundColor Red
    Write-Host "   Or run: cargo clean ; stellar contract build" -ForegroundColor Yellow
    exit 1
}

Set-Location -Path ".."
Write-Host "✅ Contract built successfully!" -ForegroundColor Green
Write-Host ""

# Step 2: Ensure .stellar directory exists
if (!(Test-Path ".stellar")) {
    New-Item -ItemType Directory -Path ".stellar" | Out-Null
}

# Step 3: Generate or load deployment identity
Write-Host "🔑 Setting up deployment identity..." -ForegroundColor Yellow

$identityName = "vaultx-deployer"

# Check if identity already exists
$existingIdentity = stellar keys show $identityName 2>$null

if ($LASTEXITCODE -ne 0) {
    Write-Host "   Generating new test identity..." -ForegroundColor Gray
    stellar keys generate $identityName --network testnet
    
    Write-Host "   ⚠️  Save your identity address - you'll need it!" -ForegroundColor Yellow
    stellar keys address $identityName
} else {
    Write-Host "   Using existing identity: $identityName" -ForegroundColor Gray
}

$deployerAddress = stellar keys address $identityName
Write-Host "   Deployer Address: $deployerAddress" -ForegroundColor Cyan
Write-Host ""

# Step 4: Fund the account (Testnet only)
Write-Host "💰 Ensuring account is funded on Testnet..." -ForegroundColor Yellow
try {
    Invoke-WebRequest -Uri "https://friendbot.stellar.org?addr=$deployerAddress" -UseBasicParsing | Out-Null
    Write-Host "✅ Account funded!" -ForegroundColor Green
} catch {
    Write-Host "⚠️  Friendbot request failed, but account may already be funded" -ForegroundColor Yellow
}
Write-Host ""

# Step 5: Deploy the contract
Write-Host "🚀 Deploying contract to Testnet..." -ForegroundColor Yellow

$wasmPath = "contract\target\wasm32v1-none\release\pockforge_contract.wasm"

if (!(Test-Path $wasmPath)) {
    Write-Host "❌ WASM file not found at: $wasmPath" -ForegroundColor Red
    exit 1
}

$contractId = stellar contract deploy `
    --wasm $wasmPath `
    --network testnet `
    --source $identityName

if ($LASTEXITCODE -eq 0) {
    Write-Host "✅ Contract deployed successfully!" -ForegroundColor Green
    Write-Host ""
    Write-Host "📝 Contract ID:" -ForegroundColor Cyan
    Write-Host "   $contractId" -ForegroundColor White
    
    # Save contract ID
    $contractId | Out-File -FilePath ".stellar\contract-id.txt" -Encoding utf8
    $deployerAddress | Out-File -FilePath ".stellar\deployer-address.txt" -Encoding utf8
    
    Write-Host ""
    Write-Host "🌐 View on Stellar Expert:" -ForegroundColor Cyan
    Write-Host "   https://stellar.expert/explorer/testnet/contract/$contractId" -ForegroundColor Blue
    Write-Host ""
    Write-Host "📋 Next steps:" -ForegroundColor Yellow
    Write-Host "   1. Run: .\scripts\initialize.ps1" -ForegroundColor White
    Write-Host "   2. Initialize the vault with an owner and balance" -ForegroundColor White
    Write-Host "   3. Use .\scripts\interact.ps1 to test the contract" -ForegroundColor White
    
} else {
    Write-Host "❌ Deployment failed!" -ForegroundColor Red
    exit 1
}
