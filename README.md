# PT-sUSDS / USDS Morpho market

Deploys a linear-discount oracle for PT-sUSDS and a Morpho Blue market
borrowing USDS against PT-sUSDS collateral, per the BA Labs risk doc.

## Run

Deploy is split into three numbered scripts — **one on-chain action each, checked
in-script**. Run them in order via the runner (keystore signer):

```bash
RPC=<rpc> ACCOUNT=<cast keystore name> ./run.sh
```

`run.sh` reads each step's **real** deployed address from the mined event and
threads it into the next step as an env var (`PT_ORACLE`, then `MORPHO_ORACLE`).
This is deliberate: `forge script`'s dry-run predicts a different `CREATE` address
than the actual broadcast for the Pendle factory, so the mined event — not the
script's return value — is the source of truth.

To run a single step by hand, export the prior step's real address first, e.g.
`PT_ORACLE=0x… forge script script/2_DeployMorphoOracle.s.sol:DeployMorphoOracle --rpc-url <rpc> --account <acct> --broadcast`.

Full-sequence dry run on a mainnet fork (no key, nothing broadcast):

```bash
ETH_RPC_URL=<rpc> forge test -vv
```

## Steps

1. **`1_DeployPtOracle`** — `createWithMarket(market, 0.10e18)` on Pendle's
   `PendleSparkLinearDiscountOracleFactory` → deploys a
   [`PendleSparkLinearDiscountOracle`](https://github.com/pendle-finance/pendle-core-v2-public/blob/main/contracts/oracles/internal/PendleSparkLinearDiscountOracle.sol),
   an 18-dec PT-sUSDS/USDS feed (`1 − timeLeft·10%/yr` → 1 USDS at maturity, no
   TWAP setup). *Check:* PT matches, 18 decimals, price equals the exact configured
   linear discount and is `< 1e18`.
   Audit: [WatchPug — SparkLinearDiscountOracle](https://github.com/pendle-finance/pendle-core-v2-public/blob/main/audits/LinearDiscountOracle/WatchPug-SparkLinearDiscountOracle.pdf).
2. **`2_DeployMorphoOracle`** — wrap it with Morpho's `ChainlinkOracleV2Factory`
   (both tokens 18 dec → 1e36). *Check:* `price() == feed × 1e18` (confirms it wraps
   step 1's feed) and in `(0.8e36, 1e36]`.
3. **`3_CreateMarket`** — `createMarket`: loan USDS, collateral PT-sUSDS,
   LLTV 91.5%, AdaptiveCurve IRM. *Check:* market exists on Morpho (`lastUpdate > 0`).

## Parameters (BA Labs doc)

| Param                | Value            |
|----------------------|------------------|
| Oracle YTM discount  | 10%              |
| PT redemption value  | 1 USDS           |
| LLTV                 | 91.5%            |
| IRM                  | AdaptiveCurve    |
| Initial supply cap   | 5M USDS *(set off-chain on the vault allocation, not a market param)* |

## Factory-only deployment

The scripts deploy **no contracts directly** — there is no `new` in any of them.
Every contract they create comes from an audited, canonical mainnet factory;
the scripts only make external calls:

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
