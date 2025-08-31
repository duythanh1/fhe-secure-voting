# FHE Secure Voting dApp

This is a demo project using **Zama's FHEVM** to build a secure and private voting application.

## Features
- Votes are encrypted on-chain using Fully Homomorphic Encryption.
- Encrypted votes can be tallied without decryption.
- Ensures privacy + transparency for governance.

## How it works
1. User submits an encrypted vote.
2. Smart contract stores the encrypted data on FHEVM.
3. Final tally is computed using FHE without exposing individual votes.

## Future work
- Add frontend for user-friendly voting.
- Deploy on a testnet with Zama FHEVM.
## Contracts
- `contracts/Voting.sol` — demo contract storing encrypted ballots and publishing an encrypted tally.
