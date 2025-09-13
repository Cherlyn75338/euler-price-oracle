// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "forge-std/interfaces/IERC20.sol";
import {IChronicle} from "src/adapter/chronicle/IChronicle.sol";
import {ChronicleOracle} from "src/adapter/chronicle/ChronicleOracle.sol";

contract ChronicleOracleAheadTest is Test {
    function test_POC_AheadnessUnderflow_Revert() public {
        address base = makeAddr("BASE");
        address quote = makeAddr("QUOTE");
        address feed = makeAddr("FEED");

        // Mock decimals
        vm.mockCall(base, abi.encodeWithSelector(IERC20.decimals.selector), abi.encode(uint8(18)));
        vm.mockCall(quote, abi.encodeWithSelector(IERC20.decimals.selector), abi.encode(uint8(18)));
        vm.mockCall(feed, abi.encodeWithSelector(IChronicle.decimals.selector), abi.encode(uint8(18)));

        ChronicleOracle oracle = new ChronicleOracle(base, quote, feed, 1 hours);

        uint256 nowTs = block.timestamp;
        vm.warp(nowTs);

        // Mock feed returns age 5 seconds in the future
        vm.mockCall(feed, abi.encodeWithSelector(IChronicle.readWithAge.selector), abi.encode(uint256(1e18), nowTs + 5));

        vm.expectRevert();
        oracle.getQuote(1e18, base, quote);
    }
}

