Carbon Tree NFT Marketplace is a Clarity smart contract project for minting, verifying, listing, and trading NFTs that represent real-world planted trees. Each NFT stores verifiable metadata such as species, location, and planted timestamp. Only approved verifiers (managed by the contract owner/TreeDAO) can mint and verify tree NFTs. A simple marketplace allows owners to list trees for sale in STX and buyers to purchase them trustlessly.

Key goals:
- Simple, single-contract design (no cross-contract calls or traits).
- Clean, verifiable NFT metadata for planted trees.
- Verifier role management by TreeDAO (contract owner can add/remove verifiers; verifiers can verify trees).
- On-chain listing and purchase with STX transfers.

## Features
- Mint: Approved verifiers (or the contract owner) mint NFTs to recipients with species, location, and planted-at timestamp.
- Verify: Verifiers can mark a tree as verified to indicate the tree has been planted and validated.
- Transfer: Owners can transfer NFTs to other principals.
- List & Buy: Owners list NFTs for a fixed price; buyers purchase with STX using a single transaction.
- Admin: Contract owner manages verifier allowlist.
- Read-only helpers: Query ownership, balances, listing status, and NFT details.

## Project layout
- `contracts/` — Clarity contracts (single contract: `carbon-tree-market.clar`).
- `tests/` — Test scaffolding created by Clarinet (you can add tests).
- `settings/` — Clarinet network config files.
- `Clarinet.toml` — Clarinet configuration.
- `package.json` — Scripts to run Clarinet commands.
- `docs/` — PR templates and commit message files.

## Getting started
Prerequisites: Clarinet installed and available on PATH.

Common commands:
- Check contracts: `clarinet check`
- Format (optional via your editor): ensure clean syntax and style.

## Contract overview
The `carbon-tree-market` contract stores:
- NFT records: owner, species, location, planted-at timestamp, verified flag.
- Listings: price and seller for each token-id when listed.
- Verifiers: principals allowed to mint and verify trees.
- Counters and helper indices for balances.

Security and constraints:
- Initialize admin: call `init-admin` once; the caller becomes admin.
- Only the admin can manage verifiers.
- Only verifiers (or admin) can mint and verify trees.
- Only the NFT owner can list, unlist, transfer, or accept a purchase.
- Purchases verify listing price and transfer STX atomically before NFT ownership is updated.

## Notes
- No cross-contract calls or trait usage.
- Single contract implementation for simplicity.
- Built to be logically correct, syntactically valid, and easy to extend.
