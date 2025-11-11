# streaming.aleo

A Leo smart contract that allows a sender to lock fungible tokens inside the program and stream them to a recipient block-by-block. The contract records the stream configuration, issues a receipt for the creator, and lets the recipient withdraw accrued funds or cancel the stream altogether.

## Key Features
- **Stream creation** – `create_stream` escrows a `token_registry.aleo/Token`, records the amount, cadence, and destination, and emits a `Receipt` for the creator.
- **Withdrawals** – `withdraw_from_stream` calculates how many tokens have accrued since the previous update and transfers that portion to the recipient while keeping the stream state consistent.
- **Cancellation paths** – Either a `Stream` owner or anyone holding a `Receipt` can cancel through `cancel_stream` / `cancel_stream_with_receipt`, which marks the stream as finalized inside the `streams` mapping.
- **Safety checks** – Futures ensure block height invariants, prevent duplicate stream identifiers, and verify that withdrawals never reference future blocks.

## Layout
```
├─ src/main.leo          # core streaming logic
├─ tests/test_streaming.leo
├─ program.json          # metadata, Leo version, dependencies
├─ build/                # artifacts emitted by `leo build`
├─ outputs/              # transition outputs from local runs
└─ .env                  # optional Leo CLI settings (network, account keys)
```

## Prerequisites
- [Leo](https://github.com/AleoHQ/leo) ^3.3.1 (matches `program.json`)
- A local Aleo account configured via `leo account new` or imported keys referenced in `.env`
- Access to the public `credits.aleo` and `token_registry.aleo` programs (default on the Aleo network)

## Setup
1. Install Leo and initialize your environment (`leo account import` / `leo account new`).
2. Clone this repository and install dependencies if needed.
3. Inspect `.env` to make sure the selected network, private key, and view key are the ones you want to use before executing any transition.

## Building & Testing
```bash
leo build          # Compiles src/main.leo into build/
leo test           # Runs tests in tests/*.leo (currently placeholder scaffolding)
```
> The existing `tests/test_streaming.leo` file contains scaffolding only. Add concrete `@test` blocks to cover positive and failure flows for the streaming transitions.

## Running Transitions
Use `leo run <transition> <args>` to exercise the contract locally. Example flows:

```bash
# 1. Create a new stream (values are illustrative only)
leo run create_stream \
  1field \
  '{ token_id: 1field, owner: aleo1..., amount: 100000u128 }' \
  100000u128 \
  10u64 \
  aleo1recipientaddress... \
  0u32

# 2. Withdraw from an existing stream
leo run withdraw_from_stream \
  '{ id: 1field, owner: aleo1recipient..., amount: 99950u128, per_block: 10u64, last_update: 10u32, token_id: 1field }' \
  20u32

# 3. Cancel with a receipt
leo run cancel_stream_with_receipt '{ owner: aleo1creator..., id: 1field }'
```
Replace the placeholder literals with real addresses, block heights, and token data that exist in your environment. When calling `create_stream`, `last_update` should be the current `block.height`—the future attached to the transition enforces this.

## Implementation Notes
- `streams: field => u32` tracks the lifecycle of each stream identifier. A value of `0u32` indicates a live stream, while a non-zero block height marks it as cancelled.
- `calculate_amount` determines both the payable amount and the remaining escrow by multiplying `per_block` by the number of elapsed blocks.
- The contract relies on `token_registry.aleo` helpers for moving tokens between owners and privacy domains. Ensure that registry program is deployed on the network you point to in `.env`.
