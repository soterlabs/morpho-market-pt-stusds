// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";

interface IPendleMarket {
    function readTokens() external view returns (address sy, address pt, address yt);
}

interface IPrincipalToken {
    function expiry() external view returns (uint256);
}

// Pendle PendleSparkLinearDiscountOracleFactory
// price = 1e18 - timeLeft * baseDiscountPerYear / 365d ; -> 1 USDS at maturity
interface ISparkLinearDiscountOracleFactory {
    function createWithMarket(address market, uint256 baseDiscountPerYear) external returns (address);
}

interface IAggregatorV3 {
    function latestRoundData()
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);
    function decimals() external view returns (uint8);
}

interface IMorphoChainlinkOracleV2Factory {
    function createMorphoChainlinkOracleV2(
        address baseVault,
        uint256 baseVaultConversionSample,
        address baseFeed1,
        address baseFeed2,
        uint256 baseTokenDecimals,
        address quoteVault,
        uint256 quoteVaultConversionSample,
        address quoteFeed1,
        address quoteFeed2,
        uint256 quoteTokenDecimals,
        bytes32 salt
    ) external returns (address);
}

interface IMorphoOracle {
    function price() external view returns (uint256);
}

struct MarketParams {
    address loanToken;
    address collateralToken;
    address oracle;
    address irm;
    uint256 lltv;
}

interface IMorpho {
    function createMarket(MarketParams memory marketParams) external;
    function market(bytes32 id)
        external
        view
        returns (
            uint128 totalSupplyAssets,
            uint128 totalSupplyShares,
            uint128 totalBorrowAssets,
            uint128 totalBorrowShares,
            uint128 lastUpdate,
            uint128 fee
        );
}

/// Shared mainnet addresses, BA Labs risk params, and a tiny address store so
/// each numbered script can hand its deployed address to the next one.
contract Config is Script {
    // Pendle (mainnet, from pendle-core-v2-public deployments/1-core.json)
    address constant PENDLE_MARKET = 0x9C560eBaF78e596cbcC27411d633a74D628dd7dC; // PT-sUSDS-26NOV2026 market
    address constant PT_SUSDS = 0xdC169AbE56461A2E0c034Da431Ac2a3ebf596094;
    address constant SPARK_LINEAR_DISCOUNT_ORACLE_FACTORY = 0x34C91651A070664279866E5f3d6B4d5F65cbbFFb;

    // Morpho (mainnet)
    address constant MORPHO = 0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb;
    address constant MORPHO_CHAINLINK_ORACLE_V2_FACTORY = 0x3A7bB36Ee3f3eE32A60e9f2b33c1e5f2E83ad766;
    address constant ADAPTIVE_CURVE_IRM = 0x870aC11D48B15DB9a138Cf899d20F13F79Ba00BC;
    address constant USDS = 0xdC035D45d973E3EC169d2276DDab16f1e407384F;

    // BA Labs doc
    uint256 constant LLTV = 0.915e18; // 91.5%
    uint256 constant BASE_DISCOUNT_PER_YEAR = 0.1e18; // 10% YTM discount

    function marketParams(address oracle) public pure returns (MarketParams memory) {
        return
            MarketParams({
                loanToken: USDS, collateralToken: PT_SUSDS, oracle: oracle, irm: ADAPTIVE_CURVE_IRM, lltv: LLTV
            });
    }

    // deployments/<chainid>.<key> holds one address, written by one script and read by the next
    function _store(string memory key, address a) internal {
        vm.createDir("deployments", true); // idempotent; step 1 may run before run.sh's mkdir
        vm.writeFile(_path(key), vm.toString(a));
    }

    function _stored(string memory key) internal view returns (address) {
        string memory p = _path(key);
        require(vm.exists(p), string.concat("missing '", key, "' - run the prior step on this chain first"));
        return vm.parseAddress(vm.readFile(p));
    }

    function _path(string memory key) private view returns (string memory) {
        return string.concat("deployments/", vm.toString(block.chainid), ".", key);
    }
}
