# PT-sUSDS / USDS Morpho market

Deploys a linear-discount oracle for PT-sUSDS and a Morpho Blue market
borrowing USDS against PT-sUSDS collateral, per the BA Labs risk doc.

## Run

```bash
# fork test (no key needed) — proves the sequence runs against live mainnet state
ETH_RPC_URL=<rpc> forge test -vv

# real deploy
forge script script/Deploy.s.sol --rpc-url <rpc> --broadcast --account <acct>
```

> The addresses printed by the fork test (oracle/market) are **simulated** —
> nothing is broadcast. Real addresses only exist after `forge script --broadcast`.

## What it does (script/Deploy.s.sol)

1. `readTokens()` on the Pendle market, assert PT == PT-sUSDS.
2. `createWithMarket(market, 0.10e18)` on Pendle's
   `PendleSparkLinearDiscountOracleFactory` → deploys a
   [`PendleSparkLinearDiscountOracle`](https://github.com/pendle-finance/pendle-core-v2-public/blob/main/contracts/oracles/internal/PendleSparkLinearDiscountOracle.sol),
   an 18-dec PT-sUSDS/USDS feed. Price is purely time-based
   (`1 − timeLeft·10%/yr`), reaching 1 USDS at maturity — no TWAP buffer /
   cardinality setup needed.
   Audit: [WatchPug — SparkLinearDiscountOracle](https://github.com/pendle-finance/pendle-core-v2-public/blob/main/audits/LinearDiscountOracle/WatchPug-SparkLinearDiscountOracle.pdf).
3. Wrap it with Morpho's `ChainlinkOracleV2Factory` (both tokens 18 dec → 1e36).
4. `createMarket`: loan USDS, collateral PT-sUSDS, LLTV 91.5%, AdaptiveCurve IRM.

## Parameters (BA Labs doc)

| Param                | Value            |
|----------------------|------------------|
| Oracle YTM discount  | 10%              |
| PT redemption value  | 1 USDS           |
| LLTV                 | 91.5%            |
| IRM                  | AdaptiveCurve    |
| Initial supply cap   | 5M USDS *(set off-chain on the vault allocation, not a market param)* |

## Factory-only deployment

The script deploys **no contracts directly** — there is no `new` in
`script/Deploy.s.sol`. Every contract it creates comes from an audited,
canonical mainnet factory; the script only makes external calls:

| Call | Factory | Deploys |
|------|---------|---------|
| `createWithMarket` | `SparkLinearDiscountOracleFactory` `0x34C91651A070664279866E5f3d6B4d5F65cbbFFb` | `PendleSparkLinearDiscountOracle` |
| `createMorphoChainlinkOracleV2` | `MorphoChainlinkOracleV2Factory` `0x3A7bB36Ee3f3eE32A60e9f2b33c1e5f2E83ad766` | `MorphoChainlinkOracleV2` |
| `createMarket` | `Morpho` (Blue singleton) `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` | *(no deploy — market state on the singleton)* |

## Addresses (mainnet)

- Pendle market PT-sUSDS-26NOV2026: `0x9C560eBaF78e596cbcC27411d633a74D628dd7dC`
- PT-sUSDS: `0xdC169AbE56461A2E0c034Da431Ac2a3ebf596094`
- USDS: `0xdC035D45d973E3EC169d2276DDab16f1e407384F`
- AdaptiveCurve IRM: `0x870aC11D48B15DB9a138Cf899d20F13F79Ba00BC`

## Audits (`audits/`)

PDFs for every contract deployed or used:

- `Pendle-WatchPug-SparkLinearDiscountOracle.pdf` — the PT oracle
- `Morpho-Oracles-Cantina.pdf`, `Morpho-Oracles-OpenZeppelin.pdf` — `MorphoChainlinkOracleV2`
- `Morpho-Blue-Cantina.pdf`, `Morpho-Blue-OpenZeppelin.pdf` — Morpho Blue
- `Morpho-AdaptiveCurveIRM-Cantina.pdf` — the IRM
