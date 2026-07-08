// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";

interface IPendleMarket {
    function readTokens() external view returns (address sy, address pt, address yt);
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

struct MarketParams {
    address loanToken;
    address collateralToken;
    address oracle;
    address irm;
    uint256 lltv;
}

interface IMorpho {
    function createMarket(MarketParams memory marketParams) external;
}

interface IMorphoOracle {
    function price() external view returns (uint256);
}

contract Deploy is Script {
    // Pendle (mainnet, from pendle-core-v2-public deployments/1-core.json)
    address constant PENDLE_MARKET = 0x9C560eBaF78e596cbcC27411d633a74D628dd7dC; // PT-sUSDS-26NOV2026 market
    address constant PT_SUSDS = 0xdC169AbE56461A2E0c034Da431Ac2a3ebf596094;
    address constant SPARK_LINEAR_DISCOUNT_ORACLE_FACTORY = 0x34C91651A070664279866E5f3d6B4d5F65cbbFFb;

    // Morpho (mainnet)
    address public constant MORPHO = 0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb;
    address constant MORPHO_CHAINLINK_ORACLE_V2_FACTORY = 0x3A7bB36Ee3f3eE32A60e9f2b33c1e5f2E83ad766;
    address constant ADAPTIVE_CURVE_IRM = 0x870aC11D48B15DB9a138Cf899d20F13F79Ba00BC;
    address constant USDS = 0xdC035D45d973E3EC169d2276DDab16f1e407384F;

    // BA Labs doc
    uint256 constant LLTV = 0.915e18; // 91.5%
    uint256 constant BASE_DISCOUNT_PER_YEAR = 0.10e18; // 10% YTM discount

    function run() external {
        vm.startBroadcast();
        deploy();
        vm.stopBroadcast();
    }

    function deploy() public returns (address ptOracle, address morphoOracle, MarketParams memory params) {
        // 1. verify market: PT token must match
        (, address pt,) = IPendleMarket(PENDLE_MARKET).readTokens();
        require(pt == PT_SUSDS, "unexpected PT token");

        // 2. linear-discount PT-sUSDS -> USDS feed (18 dec). Time-based, no TWAP buffer needed.
        ptOracle = ISparkLinearDiscountOracleFactory(SPARK_LINEAR_DISCOUNT_ORACLE_FACTORY)
            .createWithMarket(PENDLE_MARKET, BASE_DISCOUNT_PER_YEAR);
        (, int256 answer,,,) = IAggregatorV3(ptOracle).latestRoundData();
        console.log("Spark linear-discount oracle:", ptOracle);
        console.log("PT-sUSDS/USDS price (1e18):", uint256(answer));

        // 3. wrap it for Morpho: price() scaled to 1e36 (feed 18 dec, both tokens 18 dec)
        morphoOracle = IMorphoChainlinkOracleV2Factory(MORPHO_CHAINLINK_ORACLE_V2_FACTORY)
            .createMorphoChainlinkOracleV2(
            address(0), 1, ptOracle, address(0), 18, address(0), 1, address(0), address(0), 18, bytes32(0)
        );
        console.log("Morpho oracle:", morphoOracle);
        console.log("Morpho oracle price (1e36):", IMorphoOracle(morphoOracle).price());

        // 4. create the PT-sUSDS / USDS market
        params = MarketParams({
            loanToken: USDS,
            collateralToken: PT_SUSDS,
            oracle: morphoOracle,
            irm: ADAPTIVE_CURVE_IRM,
            lltv: LLTV
        });
        IMorpho(MORPHO).createMarket(params);
        console.log("Market created, id:");
        console.logBytes32(keccak256(abi.encode(params)));
    }
}
