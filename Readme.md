# 🕵️‍♂️ PrivacyVault — JoinSplit & Withdraw

> **Version:** Noir `v1.0.0-beta.13`  
> **Backend:** Barretenberg (BN254 curve)  
> **Hash Function:** Poseidon (external crate `noir-poseidon`)  
> **Author:** 0xVato — PrivacyVault MVP  
> **Last Updated:** October 2025  

---

## 🌐 Overview — What This System Does

**PrivacyVault** is a hybrid privacy and compliance system for stablecoins like **cUSD**.  

It allows users to deposit funds into a private pool **only after passing a KYC / OFAC verification** via the [Self Protocol](https://self.xyz). Once validated, the user receives **zcUSD**, a private representation of cUSD that can be transacted anonymously inside the pool.  

The Noir circuits guarantee that:

- Every transfer conserves value (no token inflation),
- Each note (zcUSD commitment) can be spent only once,
- Withdrawals are valid and authorized,  
- The system can **prove compliance without exposing user identity**.

When a user wants to exit privacy mode, they can **Withdraw** — burning their zcUSD note to reclaim their original cUSD in the public vault.

## 💬 How Everything Connects

Deposit Phase

The user passes a Self verification (KYC/OFAC).

PrivacyVault receives a callback from the Hub.

cUSD is pulled from the user and stored in the Vault.

A new zcUSD note is minted privately in the Merkle tree.

Private Transactions

The user can move funds privately using JoinSplit.

The proof ensures conservation and prevents double spending.

The ShieldedPool verifies and updates nullifiers on-chain.

Withdraw Phase

The user proves ownership of a valid note (using Withdraw circuit).

The Vault releases equivalent cUSD back to a public address.

The note’s nullifier is marked as spent.

---

## 🧠 Design Philosophy

The design follows privacy by construction and compliance by interface:

Privacy by construction:
Circuits enforce that no sensitive information (like owner or balances) ever leaves the proof.

Compliance by interface:
The Vault integrates directly with Self’s Identity Hub, ensuring only verified users can enter the private pool — merging ZK privacy with real-world KYC guarantees.

This hybrid architecture creates a privacy-preserving yet compliant layer for stablecoin transactions.

---

## 🔐 Circuit Design Summary

### 💡 Core Idea

Inside the private pool, funds exist as **notes** — encrypted commitments representing zcUSD ownership.  
Each note hides:

- The **asset ID** (e.g. zcUSD),
- The **amount** (shares in u128),
- The **receiver’s viewing key (vk)**,
- A random **salt** for unlinkability.

These commitments live in a **Merkle tree**, whose root is published on-chain.

To spend privately, the user provides a zero-knowledge proof that:

1. They know valid notes included in the current Merkle root.  
2. They haven’t spent those notes before (checked via **nullifiers**).  
3. The total input value equals total output value plus fees (conservation).  
4. The spend is bound to a specific **contract scope**, **chain ID**, and **verifier version** (anti-replay).  
5. The proof hasn’t expired (via `expiryBlock`).

---

### ⚙️ Components

| Component | Type | Purpose |
|------------|------|----------|
| **Note Commitment** | `C = Poseidon([asset_id, value, vk, salt])` | Binds hidden value and owner. |
| **Nullifier** | `N = Poseidon([owner_sk, salt, scope, asset_id])` | Ensures each note can only be spent once. |
| **Merkle Root** | Public `root: Field` | Represents current pool state; commitments are leaves. |
| **Scope** | Public `scope: Field` | Unique domain binding the proof to one contract. |
| **Chain ID** | Public `chainId: Field` | Prevents replaying proofs across chains. |
| **Verifier Version** | Public `verifierVersion: Field` | Prevents using proofs from old circuit versions. |
| **Expiry Block** | Public `expiryBlock: Field` | Time limit for proof validity. |

---

### 🧩 Circuits Overview

#### 1. **JoinSplit** — Private Transfer Within the Pool

Transfers zcUSD between shielded addresses while preserving anonymity and total supply.

### **Inputs**

- 2 inputs (existing notes)
- 2 outputs (new notes)
- Optional fee (burned to Vault or relayer)

### **Constraints**

1. **Merkle membership:** Both inputs exist in the current root.  
2. **Nullifiers:** Uniquely derived from owner secret key + salt + scope + asset.  
3. **Conservation:** `in0 + in1 = out0 + out1 + fee`.  
4. **Range checks:** Values are within safe limits (≤ 2^128−1).  
5. **Distinct outputs:** Avoids commitment malleability.  
6. **Expiry / domain binding:** Ties proof to scope, chain, and version.  

### **Public Inputs (ABI Order)**  

[root, asset_id, nullifier_0, nullifier_1,
out_commitment_0, out_commitment_1,
scope, chainId, verifierVersion, expiryBlock]

---

#### 2. **Withdraw** — Exit the Pool (Burn → Public cUSD)

Consumes a single note and proves ownership of a valid, unspent commitment.  
If the proof is valid, the Vault releases the equivalent cUSD amount publicly.

### **Inputs**

- 1 input note
- Public recipient address (hashed)
- Optional public amount (or denomination proof)

### **Constraints**

1. **Merkle membership:** Input note exists in the current root.  
2. **Nullifier:** Matches the public nullifier (anti double-spend).  
3. **Range:** Amount within limits.  
4. **Optional disclosure:** If `amount_public != 0`, it must equal note value.  
5. **Domain binding:** Scope, chainId, verifierVersion, expiryBlock tie the proof to context.

**Public Inputs (ABI Order)**  
[root, asset_id, nullifier, recipient_pubkey,
amount_public, scope, chainId, verifierVersion,
expiryBlock, withdrawal_nonce]

### 🧮 Cryptographic Guarantees

| Property | Guarantee | Enforced By |
|-----------|------------|-------------|
| **Value Conservation** | No inflation or value loss | Circuit sum constraint |
| **Nullifier Uniqueness** | Each note can only be spent once | Hash of secret + salt + scope |
| **Anonymity** | Hides sender, receiver, and amounts | Pedersen-style commitments & Merkle tree |
| **Replay Protection** | Proofs valid only for this chain & contract | scope + chainId + version |
| **Time Validity** | Proof expires after N blocks | expiryBlock public input |
| **Range Safety** | Prevents overflows / invalid values | u128 + explicit range assertions |

---

## 🔁 System Flow Diagram

Below is a conceptual flow between the smart contracts and the Noir circuits:

```mermaid
graph TD
  A[👤 User Wallet] -->|Approve & Deposit| B[🔐 PrivacyVault]
  B -->|VerifySelfProof| C[🧠 Self Verification Hub V2]
  C -->|Callback → customVerificationHook| B
  B -->|safeTransferFrom(cUSD)| D[(💰 Vault Balance)]
  B -->|Mint zcUSD Note Commitment| E[🌲 Merkle Tree (Shielded Pool)]
  E -->|zcUSD Note Created| F[🧩 Noir JoinSplit Circuit]
  F -->|Proof: 2-in/2-out JoinSplit| G[🧾 VerifierJoinSplit.sol]
  G -->|verify() = true| H[⚙️ ShieldedPool]
  H -->|Mark nullifiers used| E
  H -->|Optional Relayer Fee| D
  H -->|Proof: Withdraw 1-in| I[🧩 Noir Withdraw Circuit]
  I -->|Proof verified by| J[🧾 VerifierWithdraw.sol]
  J -->|verify() = true| B
  B -->|payoutCUSD(to, amount)| K[💸 User Public Wallet]

```

