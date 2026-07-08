// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Deploy, IMorphoOracle, MarketParams} from "../script/Deploy.s.sol";

interface IMorphoView {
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

contract DeployTest is Test {
    function test_deploy() public {
        vm.createSelectFork(vm.envOr("ETH_RPC_URL", string("https://ethereum-rpc.publicnode.com")));

        Deploy d = new Deploy();
        (, address morphoOracle, MarketParams memory params) = d.deploy();

        // PT trades at a discount but close to 1 USDS: sane bounds on the 1e36 price
        uint256 price = IMorphoOracle(morphoOracle).price();
        assertGt(price, 0.8e36);
        assertLt(price, 1.01e36);

        // market exists on Morpho
        (,,,, uint128 lastUpdate,) = IMorphoView(d.MORPHO()).market(keccak256(abi.encode(params)));
        assertGt(lastUpdate, 0);
    }
}
