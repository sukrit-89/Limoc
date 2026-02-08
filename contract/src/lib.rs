#![no_std]

use soroban_sdk::{
    contract, contracterror, contractevent, contractimpl, contracttype, Address, Env,
};

// =========================
// Errors
// =========================

#[contracterror]
#[derive(Copy, Clone, Debug, Eq, PartialEq)]
#[repr(u32)]
pub enum Error {
    WalletNotFound = 1,
    InsufficientAllowance = 2,
    InsufficientVaultBalance = 3,
    Unauthorized = 4,
    InvalidAmount = 5,
}

// =========================
// Storage
// =========================

#[contracttype]
#[derive(Clone)]
pub enum DataKey {
    Owner,
    Balance,
    Allowance(Address),
}

#[contracttype]
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AllowanceData {
    pub limit: i128,
    pub spent: i128,
}

// =========================
// Events
// =========================

#[contractevent]
pub struct VaultInitializedEvent {
    pub owner: Address,
    pub balance: i128,
}

#[contractevent]
pub struct AllowanceSetEvent {
    pub wallet: Address,
    pub limit: i128,
}

#[contractevent]
pub struct SpendExecutedEvent {
    pub wallet: Address,
    pub amount: i128,
    pub remaining: i128,
}

// =========================
// Contract
// =========================

#[contract]
pub struct PockForge;

#[contractimpl]
impl PockForge {
    pub fn initialize(env: Env, owner: Address, initial_balance: i128) -> Result<(), Error> {
        if initial_balance <= 0 {
            return Err(Error::InvalidAmount);
        }

        owner.require_auth();

        if env.storage().instance().has(&DataKey::Owner) {
            return Err(Error::Unauthorized);
        }

        env.storage().instance().set(&DataKey::Owner, &owner);
        env.storage().instance().set(&DataKey::Balance, &initial_balance);

        VaultInitializedEvent {
            owner,
            balance: initial_balance,
        }
        .publish(&env);

        Ok(())
    }

    pub fn set_allowance(env: Env, wallet: Address, limit: i128) -> Result<(), Error> {
        if limit <= 0 {
            return Err(Error::InvalidAmount);
        }

        let owner: Address = env
            .storage()
            .instance()
            .get(&DataKey::Owner)
            .ok_or(Error::Unauthorized)?;

        owner.require_auth();

        let allowance = AllowanceData { limit, spent: 0 };

        env.storage()
            .instance()
            .set(&DataKey::Allowance(wallet.clone()), &allowance);

        AllowanceSetEvent { wallet, limit }.publish(&env);

        Ok(())
    }

    pub fn spend(env: Env, wallet: Address, amount: i128) -> Result<(), Error> {
        if amount <= 0 {
            return Err(Error::InvalidAmount);
        }

        wallet.require_auth();

        let mut allowance: AllowanceData = env
            .storage()
            .instance()
            .get(&DataKey::Allowance(wallet.clone()))
            .ok_or(Error::WalletNotFound)?;

        let remaining = allowance.limit - allowance.spent;
        if amount > remaining {
            return Err(Error::InsufficientAllowance);
        }

        let mut balance: i128 = env
            .storage()
            .instance()
            .get(&DataKey::Balance)
            .ok_or(Error::InsufficientVaultBalance)?;

        if amount > balance {
            return Err(Error::InsufficientVaultBalance);
        }

        allowance.spent += amount;
        balance -= amount;

        env.storage()
            .instance()
            .set(&DataKey::Allowance(wallet.clone()), &allowance);
        env.storage().instance().set(&DataKey::Balance, &balance);

        SpendExecutedEvent {
            wallet,
            amount,
            remaining: allowance.limit - allowance.spent,
        }
        .publish(&env);

        Ok(())
    }

    // Read methods

    pub fn get_allowance(env: Env, wallet: Address) -> Option<(i128, i128)> {
        env.storage()
            .instance()
            .get::<DataKey, AllowanceData>(&DataKey::Allowance(wallet))
            .map(|d| (d.limit, d.spent))
    }

    pub fn get_remaining(env: Env, wallet: Address) -> Option<i128> {
        env.storage()
            .instance()
            .get::<DataKey, AllowanceData>(&DataKey::Allowance(wallet))
            .map(|d| d.limit - d.spent)
    }

    pub fn get_balance(env: Env) -> Option<i128> {
        env.storage().instance().get(&DataKey::Balance)
    }

    pub fn get_owner(env: Env) -> Option<Address> {
        env.storage().instance().get(&DataKey::Owner)
    }
}

#[cfg(test)]
mod test {
    use super::*;
    use soroban_sdk::{testutils::Address as _, Env};

    // ==================== HAPPY PATH TESTS ====================

    #[test]
    fn test_initialize_vault() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let initial_balance: i128 = 10000;

        let result = client
            .mock_auths(&[(&owner, &[])])
            .try_initialize(&owner, &initial_balance);

        assert!(result.is_ok());
        assert_eq!(client.get_balance(), Some(initial_balance));
        assert_eq!(client.get_owner(), Some(owner.clone()));
    }

    #[test]
    fn test_set_allowance() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);
        let initial_balance: i128 = 10000;
        let allowance_limit: i128 = 500;

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &initial_balance);

        let result = client
            .mock_auths(&[(&owner, &[])])
            .try_set_allowance(&wallet, &allowance_limit);

        assert!(result.is_ok());
        
        let (limit, spent) = client.get_allowance(&wallet).unwrap();
        assert_eq!(limit, allowance_limit);
        assert_eq!(spent, 0);
    }

    #[test]
    fn test_spend_within_allowance() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);
        let initial_balance: i128 = 10000;
        let allowance_limit: i128 = 500;
        let spend_amount: i128 = 200;

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &initial_balance);

        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet, &allowance_limit);

        let result = client
            .mock_auths(&[(&wallet, &[])])
            .try_spend(&wallet, &spend_amount);

        assert!(result.is_ok());

        // Verify balances updated correctly
        assert_eq!(client.get_balance(), Some(initial_balance - spend_amount));
        
        let (limit, spent) = client.get_allowance(&wallet).unwrap();
        assert_eq!(limit, allowance_limit);
        assert_eq!(spent, spend_amount);
        
        let remaining = client.get_remaining(&wallet).unwrap();
        assert_eq!(remaining, allowance_limit - spend_amount);
    }

    #[test]
    fn test_multiple_wallets_independence() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet1 = Address::generate(&env);
        let wallet2 = Address::generate(&env);
        let initial_balance: i128 = 10000;

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &initial_balance);

        // Set different allowances
        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet1, &500);

        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet2, &1000);

        // Wallet1 spends
        client
            .mock_auths(&[(&wallet1, &[])])
            .spend(&wallet1, &200);

        // Verify wallet2 is unaffected
        let remaining1 = client.get_remaining(&wallet1).unwrap();
        let remaining2 = client.get_remaining(&wallet2).unwrap();
        
        assert_eq!(remaining1, 300);
        assert_eq!(remaining2, 1000);
    }

    #[test]
    fn test_get_functions() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &10000);

        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet, &500);

        // Test all read functions
        assert_eq!(client.get_owner(), Some(owner));
        assert_eq!(client.get_balance(), Some(10000));
        
        let (limit, spent) = client.get_allowance(&wallet).unwrap();
        assert_eq!(limit, 500);
        assert_eq!(spent, 0);
        
        assert_eq!(client.get_remaining(&wallet), Some(500));
    }

    // ==================== ERROR PATH TESTS ====================

    #[test]
    #[should_panic(expected = "Error(Contract, #5)")]
    fn test_initialize_invalid_amount_zero() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &0);
    }

    #[test]
    #[should_panic(expected = "Error(Contract, #5)")]
    fn test_initialize_invalid_amount_negative() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &-100);
    }

    #[test]
    #[should_panic(expected = "Error(Contract, #4)")]
    fn test_initialize_already_initialized() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &10000);

        // Try to initialize again
        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &5000);
    }

    #[test]
    #[should_panic(expected = "Error(Contract, #5)")]
    fn test_set_allowance_invalid_amount() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &10000);

        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet, &0);
    }

    #[test]
    #[should_panic(expected = "Error(Contract, #4)")]
    fn test_set_allowance_unauthorized() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let non_owner = Address::generate(&env);
        let wallet = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &10000);

        // Non-owner tries to set allowance
        client
            .mock_auths(&[(&non_owner, &[])])
            .set_allowance(&wallet, &500);
    }

    #[test]
    #[should_panic(expected = "Error(Contract, #1)")]
    fn test_spend_wallet_not_found() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &10000);

        // Wallet tries to spend without allowance
        client
            .mock_auths(&[(&wallet, &[])])
            .spend(&wallet, &100);
    }

    #[test]
    #[should_panic(expected = "Error(Contract, #2)")]
    fn test_spend_insufficient_allowance() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &10000);

        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet, &500);

        // Try to spend more than allowance
        client
            .mock_auths(&[(&wallet, &[])])
            .spend(&wallet, &600);
    }

    #[test]
    #[should_panic(expected = "Error(Contract, #3)")]
    fn test_spend_insufficient_vault_balance() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &100);

        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet, &500);

        // Allowance is 500 but vault only has 100
        client
            .mock_auths(&[(&wallet, &[])])
            .spend(&wallet, &200);
    }

    #[test]
    #[should_panic(expected = "Error(Contract, #5)")]
    fn test_spend_invalid_amount() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &10000);

        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet, &500);

        client
            .mock_auths(&[(&wallet, &[])])
            .spend(&wallet, &0);
    }

    #[test]
    fn test_sequential_spends() {
        let env = Env::default();
        let contract_id = env.register_contract(None, PockForge);
        let client = PockForgeClient::new(&env, &contract_id);

        let owner = Address::generate(&env);
        let wallet = Address::generate(&env);

        client
            .mock_auths(&[(&owner, &[])])
            .initialize(&owner, &10000);

        client
            .mock_auths(&[(&owner, &[])])
            .set_allowance(&wallet, &500);

        // First spend
        client
            .mock_auths(&[(&wallet, &[])])
            .spend(&wallet, &200);

        assert_eq!(client.get_remaining(&wallet), Some(300));

        // Second spend
        client
            .mock_auths(&[(&wallet, &[])])
            .spend(&wallet, &100);

        assert_eq!(client.get_remaining(&wallet), Some(200));
        assert_eq!(client.get_balance(), Some(9700));
    }
}
