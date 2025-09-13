// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {Test, stdError} from "forge-std/Test.sol";
import {IPriceOracle} from "src/interfaces/IPriceOracle.sol";
import {RedstoneCoreOracleHarness} from "test/adapter/redstone/RedstoneCoreOracleHarness.sol";

contract RedstoneCoreOracleOverflowTest is Test {
    // Base/quote are arbitrary addresses; _getDecimals defaults to 18 for EOAs
    address internal constant BASE = address(0xBEEF);
    address internal constant QUOTE = address(0xCAFE);

    // Redstone defaults to 8 decimals for many feeds
    uint8 internal constant FEED_DECIMALS = 8;

    // Small staleness to keep tests simple
    uint32 internal constant MAX_STALENESS = 300; // 5 minutes

    RedstoneCoreOracleHarness internal oracle;

    function setUp() public {
        oracle = new RedstoneCoreOracleHarness(BASE, QUOTE, bytes32(uint256(0x01)), FEED_DECIMALS, MAX_STALENESS);
    }

    function test_OverflowForward_Reverts_WhenPriceExceedsThreshold() public {
        // With baseDecimals=quoteDecimals=18 (default), priceScale = 1e18
        uint256 priceScale = 10 ** 18;
        // Overflow threshold for price is floor(type(uint256).max / priceScale)
        uint256 threshold = type(uint256).max / priceScale;

        // price must fit into uint208 per adapter constraints
        uint256 overflowPrice = threshold + 1;
        if (overflowPrice > type(uint208).max) {
            // If threshold already exceeds uint208, pick max uint208 to still overflow
            overflowPrice = type(uint208).max;
        }

        // Set Redstone cached price to overflowPrice with a valid timestamp
        uint256 nowTs = block.timestamp;
        oracle.setPrice(overflowPrice, nowTs * 1000);
        vm.expectRevert();
        oracle.updatePrice(uint48(nowTs));
        // Note: updatePrice itself may revert on overflow at calc time in later getQuote,
        // but if provider price exceeds uint208 max, update would revert earlier.

        // If updatePrice did not revert (i.e., overflowPrice <= uint208), then calling getQuote will overflow
        // Prepare a safe (non-increasing) timestamp and set an acceptable price at threshold to pass update
        uint256 safePrice = threshold;
        if (safePrice > type(uint208).max) {
            // If threshold is above uint208, clamp to max so we can update successfully
            safePrice = type(uint208).max;
        }
        // Update with safe price
        oracle.setPrice(safePrice, nowTs * 1000);
        oracle.updatePrice(uint48(nowTs));

        // Now increase the cached price slightly (still <= uint208) to guarantee overflow during getQuote
        uint256 cachedBump = safePrice < type(uint208).max ? 1 : 0;
        if (cachedBump == 1) {
            oracle.setPrice(safePrice + 1, nowTs * 1000);
            oracle.updatePrice(uint48(nowTs));

            // Expect arithmetic overflow on priceScale * unitPrice in forward path
            vm.expectRevert(stdError.arithmeticError);
            IPriceOracle(address(oracle)).getQuote(1, BASE, QUOTE);
        }
    }

    function test_NoOverflowForward_Succeeds_AtOrBelowThreshold() public {
        uint256 priceScale = 10 ** 18; // quoteDecimals=18
        uint256 threshold = type(uint256).max / priceScale;
        uint256 nowTs = block.timestamp;

        uint256 priceAtThreshold = threshold;
        if (priceAtThreshold > type(uint208).max) {
            priceAtThreshold = type(uint208).max;
        }

        // Update cache at threshold
        oracle.setPrice(priceAtThreshold, nowTs * 1000);
        oracle.updatePrice(uint48(nowTs));

        // Should not overflow
        uint256 outAmount = IPriceOracle(address(oracle)).getQuote(1, BASE, QUOTE);
        // Minimal sanity: result is non-zero for positive price
        assertGt(outAmount, 0);
    }

    function test_OverflowInverse_Reverts_WhenPriceExceedsThreshold() public {
        // Inverse path multiplies in denominator: priceScale * unitPrice
        uint256 priceScale = 10 ** 18; // quoteDecimals=18
        uint256 threshold = type(uint256).max / priceScale;
        uint256 nowTs = block.timestamp;

        uint256 priceJustAbove = threshold + 1;
        if (priceJustAbove > type(uint208).max) {
            priceJustAbove = type(uint208).max;
        }

        // Update cache
        oracle.setPrice(priceJustAbove, nowTs * 1000);
        oracle.updatePrice(uint48(nowTs));

        // Expect arithmetic overflow in inverse path when multiplying denominator
        vm.expectRevert(stdError.arithmeticError);
        IPriceOracle(address(oracle)).getQuote(1, QUOTE, BASE);
    }

    function test_NoOverflowInverse_Succeeds_AtThreshold() public {
        uint256 priceScale = 10 ** 18;
        uint256 threshold = type(uint256).max / priceScale;
        uint256 nowTs = block.timestamp;

        uint256 priceAtThreshold = threshold;
        if (priceAtThreshold > type(uint208).max) {
            priceAtThreshold = type(uint208).max;
        }

        oracle.setPrice(priceAtThreshold, nowTs * 1000);
        oracle.updatePrice(uint48(nowTs));

        uint256 outAmount = IPriceOracle(address(oracle)).getQuote(1, QUOTE, BASE);
        assertGt(outAmount, 0);
    }
}

