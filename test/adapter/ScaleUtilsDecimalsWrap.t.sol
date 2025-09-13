// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "forge-std/interfaces/IERC20.sol";
import {AggregatorV3Interface} from "src/adapter/chainlink/AggregatorV3Interface.sol";
import {ChainlinkOracle} from "src/adapter/chainlink/ChainlinkOracle.sol";
import {Errors} from "src/lib/Errors.sol";

contract Decimals250Token {
    function decimals() external pure returns (uint8) { return 250; }
}
contract Decimals18Token {
    function decimals() external pure returns (uint8) { return 18; }
}

contract StubAggregator is AggregatorV3Interface {
    function decimals() external pure override returns (uint8) { return 18; }
    function description() external pure override returns (string memory) { return "stub"; }
    function version() external pure override returns (uint256) { return 1; }
    function getRoundData(uint80) external pure override returns (uint80,int256,uint256,uint256,uint80) {
        return (0, int256(1e18), 0, block.timestamp, 0);
    }
    function latestRoundData() external view override returns (uint80,int256,uint256,uint256,uint80) {
        return (0, int256(1e18), 0, block.timestamp, 0);
    }
}

contract ScaleUtilsDecimalsWrapTest is Test {
    function test_POC_DecimalsWrap_Base250_Quote18_AllowsConstruction_UsesWrappedExponent() public {
        // baseDecimals=250 (absurd), quoteDecimals=18 (common), feedDecimals=18
        address base = address(new Decimals250Token());
        address quote = address(new Decimals18Token());
        address feed = address(new StubAggregator());

        // This should NOT revert in constructor because priceExponent=quoteDecimals=18 <= MAX_EXPONENT.
        ChainlinkOracle oracle = new ChainlinkOracle(base, quote, feed, 1 hours);

        // Now request a quote and validate that wrapping occurred: feed+base = 18+250 = 268 -> uint8(268)=12
        uint256 inAmount = 1e18;
        uint256 outAmount = oracle.getQuote(inAmount, base, quote);

        // Expected result under WRAPPED exponent behavior used by current implementation
        // priceScale = 10^18, feedScale = 10^12, unitPrice = 1e18
        uint256 expected = (inAmount * 1e18 * 1e18) / 1e12;
        assertEq(outAmount, expected);
    }
}

