# VaultX Contract Interaction Script
# Interactive menu for testing deployed contract

function Show-Menu {
    Clear-Host
    Write-Host "╔══════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║   VaultX Contract Testing Interface     ║" -ForegroundColor Cyan
    Write-Host "╚══════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "📄 Contract: $contractId" -ForegroundColor Gray
    Write-Host ""
    Write-Host "Choose an action:" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  📤 WRITE OPERATIONS" -ForegroundColor Cyan
    Write-Host "    1. Set Allowance" -ForegroundColor White
    Write-Host "    2. Execute Spend" -ForegroundColor White
    Write-Host ""
    Write-Host "  📥 READ OPERATIONS" -ForegroundColor Cyan
    Write-Host "    3. Get Allowance (limit & spent)" -ForegroundColor White
    Write-Host "    4. Get Remaining Allowance" -ForegroundColor White
    Write-Host "    5. Get Vault Balance" -ForegroundColor White
    Write-Host "    6. Get Owner" -ForegroundColor White
    Write-Host ""
    Write-Host "  🛠️  UTILITIES" -ForegroundColor Cyan
    Write-Host "    7. View All State" -ForegroundColor White
    Write-Host "    8. Generate Test Wallet" -ForegroundColor White
    Write-Host "    9. List Identities" -ForegroundColor White
    Write-Host "    0. Exit" -ForegroundColor White
    Write-Host ""
}

function Set-Allowance {
    Write-Host ""
    Write-Host "━━━━ Set Allowance ━━━━" -ForegroundColor Yellow
    
    $wallet = Read-Host "Enter wallet address (or identity name)"
    
    # Check if it's an identity name
    $walletAddress = stellar keys address $wallet 2>$null
    if ($LASTEXITCODE -eq 0) {
        $walletAddress = $walletAddress.Trim()
    }
    else {
        $walletAddress = $wallet
    }
    
    $limit = Read-Host "Enter allowance limit"
    
    Write-Host "🔐 Calling set_allowance (requires owner auth)..." -ForegroundColor Gray
    
    stellar contract invoke `
        --id $contractId `
        --source vaultx-deployer `
        --network testnet `
        -- `
        set_allowance `
        --wallet $walletAddress `
        --limit $limit
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ Allowance set successfully!" -ForegroundColor Green
    }
    else {
        Write-Host "❌ Failed to set allowance" -ForegroundColor Red
    }
    
    Read-Host "`nPress Enter to continue"
}

function Execute-Spend {
    Write-Host ""
    Write-Host "━━━━ Execute Spend ━━━━" -ForegroundColor Yellow
    
    $wallet = Read-Host "Enter wallet identity name to spend as"
    
    # Get wallet address
    $walletAddress = stellar keys address $wallet 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "❌ Identity not found: $wallet" -ForegroundColor Red
        Read-Host "Press Enter to continue"
        return
    }
    $walletAddress = $walletAddress.Trim()
    
    $amount = Read-Host "Enter amount to spend"
    
    Write-Host "💸 Executing spend..." -ForegroundColor Gray
    
    stellar contract invoke `
        --id $contractId `
        --source $wallet `
        --network testnet `
        -- `
        spend `
        --wallet $walletAddress `
        --amount $amount
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ Spend executed successfully!" -ForegroundColor Green
    }
    else {
        Write-Host "❌ Spend failed (check allowance or vault balance)" -ForegroundColor Red
    }
    
    Read-Host "`nPress Enter to continue"
}

function Get-Allowance {
    Write-Host ""
    Write-Host "━━━━ Get Allowance ━━━━" -ForegroundColor Yellow
    
    $wallet = Read-Host "Enter wallet address (or identity name)"
    
    # Check if it's an identity name
    $walletAddress = stellar keys address $wallet 2>$null
    if ($LASTEXITCODE -eq 0) {
        $walletAddress = $walletAddress.Trim()
    }
    else {
        $walletAddress = $wallet
    }
    
    Write-Host "📊 Querying allowance..." -ForegroundColor Gray
    
    stellar contract invoke `
        --id $contractId `
        --network testnet `
        -- `
        get_allowance `
        --wallet $walletAddress
    
    Read-Host "`nPress Enter to continue"
}

function Get-Remaining {
    Write-Host ""
    Write-Host "━━━━ Get Remaining Allowance ━━━━" -ForegroundColor Yellow
    
    $wallet = Read-Host "Enter wallet address (or identity name)"
    
    # Check if it's an identity name
    $walletAddress = stellar keys address $wallet 2>$null
    if ($LASTEXITCODE -eq 0) {
        $walletAddress = $walletAddress.Trim()
    }
    else {
        $walletAddress = $wallet
    }
    
    Write-Host "📊 Querying remaining allowance..." -ForegroundColor Gray
    
    stellar contract invoke `
        --id $contractId `
        --network testnet `
        -- `
        get_remaining `
        --wallet $walletAddress
    
    Read-Host "`nPress Enter to continue"
}

function Get-Balance {
    Write-Host ""
    Write-Host "━━━━ Get Vault Balance ━━━━" -ForegroundColor Yellow
    
    stellar contract invoke `
        --id $contractId `
        --network testnet `
        -- `
        get_balance
    
    Read-Host "`nPress Enter to continue"
}

function Get-Owner {
    Write-Host ""
    Write-Host "━━━━ Get Owner ━━━━" -ForegroundColor Yellow
    
    stellar contract invoke `
        --id $contractId `
        --network testnet `
        -- `
        get_owner
    
    Read-Host "`nPress Enter to continue"
}

function View-AllState {
    Write-Host ""
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
    Write-Host "   VaultX Contract State" -ForegroundColor Cyan
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
    Write-Host ""
    
    Write-Host "👤 Owner:" -ForegroundColor Yellow
    stellar contract invoke --id $contractId --network testnet -- get_owner
    Write-Host ""
    
    Write-Host "💰 Vault Balance:" -ForegroundColor Yellow
    stellar contract invoke --id $contractId --network testnet -- get_balance
    Write-Host ""
    
    Write-Host "🔑 Check specific wallet allowances using option 3" -ForegroundColor Gray
    
    Read-Host "`nPress Enter to continue"
}

function Generate-TestWallet {
    Write-Host ""
    Write-Host "━━━━ Generate Test Wallet ━━━━" -ForegroundColor Yellow
    
    $walletName = Read-Host "Enter name for test wallet (e.g., alice, bob, carol)"
    
    stellar keys generate $walletName --network testnet
    
    $address = stellar keys address $walletName
    Write-Host ""
    Write-Host "✅ Generated wallet: $walletName" -ForegroundColor Green
    Write-Host "   Address: $address" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "💰 Funding from Friendbot..." -ForegroundColor Gray
    Invoke-WebRequest -Uri "https://friendbot.stellar.org?addr=$address" -UseBasicParsing | Out-Null
    Write-Host "✅ Funded!" -ForegroundColor Green
    
    Read-Host "`nPress Enter to continue"
}

function List-Identities {
    Write-Host ""
    Write-Host "━━━━ Available Identities ━━━━" -ForegroundColor Yellow
    Write-Host ""
    
    stellar keys list
    
    Read-Host "`nPress Enter to continue"
}

# Main Script
if (!(Test-Path ".stellar\contract-id.txt")) {
    Write-Host "❌ Contract not deployed yet. Run: .\scripts\deploy.ps1" -ForegroundColor Red
    exit 1
}

$contractId = Get-Content ".stellar\contract-id.txt" -Raw
$contractId = $contractId.Trim()

do {
    Show-Menu
    $choice = Read-Host "Enter choice"
    
    switch ($choice) {
        "1" { Set-Allowance }
        "2" { Execute-Spend }
        "3" { Get-Allowance }
        "4" { Get-Remaining }
        "5" { Get-Balance }
        "6" { Get-Owner }
        "7" { View-AllState }
        "8" { Generate-TestWallet }
        "9" { List-Identities }
        "0" { 
            Write-Host ""
            Write-Host "👋 Goodbye!" -ForegroundColor Cyan
            break
        }
        default {
            Write-Host "❌ Invalid choice" -ForegroundColor Red
            Start-Sleep -Seconds 1
        }
    }
} while ($choice -ne "0")
