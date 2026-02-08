# VaultX Contract Initialization Script
# Initializes the deployed contract with owner and initial balance

Write-Host "🎯 VaultX Contract Initialization" -ForegroundColor Cyan
Write-Host "===================================" -ForegroundColor Cyan
Write-Host ""

# Check if contract is deployed
if (!(Test-Path ".stellar\contract-id.txt")) {
    Write-Host "❌ Contract not deployed yet. Run: .\scripts\deploy.ps1" -ForegroundColor Red
    exit 1
}

$contractId = Get-Content ".stellar\contract-id.txt" -Raw
$contractId = $contractId.Trim()

Write-Host "📄 Contract ID: $contractId" -ForegroundColor Gray
Write-Host ""

# Get owner identity
Write-Host "👤 Who will be the vault owner?" -ForegroundColor Yellow
Write-Host "   1. Deployer identity (vaultx-deployer)" -ForegroundColor White
Write-Host "   2. Custom identity" -ForegroundColor White
$ownerChoice = Read-Host "Enter choice (1 or 2)"

if ($ownerChoice -eq "1") {
    $ownerIdentity = "vaultx-deployer"
}
else {
    $ownerIdentity = Read-Host "Enter identity name"
}

$ownerAddress = stellar keys address $ownerIdentity

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Identity not found: $ownerIdentity" -ForegroundColor Red
    Write-Host "   Available identities:" -ForegroundColor Yellow
    stellar keys list
    exit 1
}

Write-Host "✅ Owner: $ownerAddress" -ForegroundColor Green
Write-Host ""

# Get initial balance
Write-Host "💰 Enter initial vault balance (e.g., 100000):" -ForegroundColor Yellow
$balance = Read-Host "Balance"

if ([string]::IsNullOrWhiteSpace($balance)) {
    Write-Host "❌ Balance cannot be empty" -ForegroundColor Red
    exit 1
}

# Validate balance is a number
try {
    $balanceNum = [int64]$balance
    if ($balanceNum -le 0) {
        Write-Host "❌ Balance must be greater than 0" -ForegroundColor Red
        exit 1
    }
}
catch {
    Write-Host "❌ Invalid balance: must be a positive number" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "🚀 Initializing contract..." -ForegroundColor Yellow
Write-Host "   Owner: $ownerAddress" -ForegroundColor Gray
Write-Host "   Balance: $balance" -ForegroundColor Gray
Write-Host ""

# Call initialize function
stellar contract invoke `
    --id $contractId `
    --source $ownerIdentity `
    --network testnet `
    -- `
    initialize `
    --owner $ownerAddress `
    --initial_balance $balance

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "✅ Contract initialized successfully!" -ForegroundColor Green
    Write-Host ""
    Write-Host "📊 Contract Status:" -ForegroundColor Cyan
    
    # Query contract state
    Write-Host "   Querying owner..." -ForegroundColor Gray
    stellar contract invoke --id $contractId --network testnet -- get_owner
    
    Write-Host "   Querying balance..." -ForegroundColor Gray
    stellar contract invoke --id $contractId --network testnet -- get_balance
    
    Write-Host ""
    Write-Host "📋 Next steps:" -ForegroundColor Yellow
    Write-Host "   Run: .\scripts\interact.ps1" -ForegroundColor White
    Write-Host "   to set allowances and test spending" -ForegroundColor White
    
}
else {
    Write-Host ""
    Write-Host "❌ Initialization failed!" -ForegroundColor Red
}
