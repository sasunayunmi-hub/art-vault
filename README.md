
ArtVault is a Clarity smart contract that powers an on-chain digital art museum. It lets artists mint non-fungible tokens (NFTs) representing artworks and curators assemble time-bound, titled exhibitions using those NFTs. The goal is to keep the mechanics simple, transparent, and verifiable on-chain without cross-contract calls or trait dependencies.

## Core Concepts

- Artwork NFT: A unique token identified by `token-id` owned by a principal. Each token stores a permanent content URI and optional name.
- Exhibition: A curator-defined collection identified by `exhibit-id`, with a title, schedule (block heights), status, and curator note. Tokens can be added or removed by the curator.
- Status Lifecycle: Planned (0) → Live (1) → Archived (2). The curator transitions status as needed.

## Feature Overview

- Mint: Anyone can mint a new artwork to a chosen recipient principal with a content URI and name.
- Transfer: Token owners can transfer their artwork to another principal.
- Burn: Token owners can burn their artwork, removing it from circulation and any exhibitions.
- Exhibition Management: Any principal can create an exhibition they curate, set its status, update metadata, and add/remove tokens.
- Read APIs: Query token ownership, metadata, exhibition details, membership checks, and counts.

## Design Goals

- No cross-contract calls or traits; self-contained logic.
- Clear data model using `define-map` and `define-data-var`.
- Small, composable functions with explicit validation and typed responses.

## Data Model

- `next-token-id: uint` – auto-incrementing counter
- `next-exhibit-id: uint` – auto-incrementing counter
- `token-owners: {id} -> {owner}`
- `token-uris: {id} -> {uri, name}`
- `exhibitions: {id} -> {title, curator, status, start-height, end-height, note}`
- `exhibit-membership: {exhibit-id, token-id} -> {present}`

## Public Functions (selected)

- `(mint recipient uri name)` → `response uint` token-id
- `(transfer token-id to)` → `response bool`
- `(burn token-id)` → `response bool`
- `(create-exhibition title start-height end-height note)` → `response uint` exhibit-id
- `(set-exhibition-status exhibit-id status)` → `response bool`
- `(update-exhibition exhibit-id title note start-height end-height)` → `response bool`
- `(add-to-exhibition exhibit-id token-id)` → `response bool`
- `(remove-from-exhibition exhibit-id token-id)` → `response bool`

## Read-Only Functions (selected)

- `(get-owner token-id)` → `(optional principal)`
- `(get-token-uri token-id)` → `(optional (string-utf8 256))`
- `(get-token-name token-id)` → `(optional (string-utf8 64))`
- `(get-exhibition exhibit-id)` → `(optional { ... })`
- `(is-member exhibit-id token-id)` → `bool`
- `(count-members exhibit-id)` → `uint` (tracked counter)

## Development

- Create the contract: `clarinet contract new art-vault`
- Check syntax and types: `clarinet check`

## Notes

- Block heights are used for scheduling; there is no automatic status enforcement, but helpers are provided and curators can update status.
- All state changes return typed `response` values with clear error codes.
