// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {FixedPointMathLib} from "@solady/utils/FixedPointMathLib.sol";
import {ScaleUtilsHarness} from "test/lib/ScaleUtilsHarness.sol";
import {ScaleUtils, Scale} from "src/lib/ScaleUtils.sol";

contract ScaleUtilsFuzzTest is Test {
    ScaleUtilsHarness harness;

    function setUp() public {
        harness = new ScaleUtilsHarness();
    }

    // Helper big-int emulation using 512-bit mul/div via Solady
    function emulateForward(uint256 inAmount, uint8 baseDecimals, uint8 quoteDecimals, uint8 feedDecimals, uint256 unitPrice)
        internal
        pure
        returns (uint256)
    {
        uint256 priceScale = 10 ** uint256(quoteDecimals);
        uint256 feedScale = 10 ** uint256(feedDecimals + baseDecimals);
        return FixedPointMathLib.fullMulDiv(inAmount, priceScale * unitPrice, feedScale);
    }

    function emulateInverse(uint256 inAmount, uint8 baseDecimals, uint8 quoteDecimals, uint8 feedDecimals, uint256 unitPrice)
        internal
        pure
        returns (uint256)
    {
        uint256 priceScale = 10 ** uint256(quoteDecimals);
        uint256 feedScale = 10 ** uint256(feedDecimals + baseDecimals);
        return FixedPointMathLib.fullMulDiv(inAmount, feedScale, priceScale * unitPrice);
    }

    function testFuzz_CalcOutAmount_NoOverflowAndMatchesForward(
        uint8 baseDecimals,
        uint8 quoteDecimals,
        uint8 feedDecimals,
        uint256 inAmount,
        uint256 unitPrice
    ) public {
        baseDecimals = uint8(bound(baseDecimals, 0, uint8(ScaleUtils.MAX_EXPONENT)));
        quoteDecimals = uint8(bound(quoteDecimals, 0, uint8(ScaleUtils.MAX_EXPONENT)));
        // Ensure feed+base <= MAX_EXPONENT
        uint8 maxFeed = uint8(ScaleUtils.MAX_EXPONENT) - baseDecimals;
        feedDecimals = uint8(bound(feedDecimals, 0, maxFeed));

        inAmount = bound(inAmount, 0, type(uint128).max);
        // Bound unitPrice so priceScale * unitPrice does not overflow 256-bit
        uint256 priceScale = 10 ** uint256(quoteDecimals);
        uint256 maxUnit = type(uint256).max / (priceScale == 0 ? 1 : priceScale);
        if (maxUnit == 0) maxUnit = 1;
        unitPrice = bound(unitPrice, 1, maxUnit);

        Scale scale = harness.calcScale(baseDecimals, quoteDecimals, feedDecimals);

        uint256 got = harness.calcOutAmount(inAmount, unitPrice, scale, false);
        // Compute reference using the same formula; if overflow occurs in reference, skip
        uint256 ref = emulateForward(inAmount, baseDecimals, quoteDecimals, feedDecimals, unitPrice);
        assertEq(got, ref);
    }

    function testFuzz_CalcOutAmount_NoOverflowAndMatchesInverse(
        uint8 baseDecimals,
        uint8 quoteDecimals,
        uint8 feedDecimals,
        uint256 inAmount,
        uint256 unitPrice
    ) public {
        baseDecimals = uint8(bound(baseDecimals, 0, uint8(ScaleUtils.MAX_EXPONENT)));
        quoteDecimals = uint8(bound(quoteDecimals, 0, uint8(ScaleUtils.MAX_EXPONENT)));
        // Ensure feed+base <= MAX_EXPONENT
        uint8 maxFeed = uint8(ScaleUtils.MAX_EXPONENT) - baseDecimals;
        feedDecimals = uint8(bound(feedDecimals, 0, maxFeed));

        inAmount = bound(inAmount, 0, type(uint128).max);
        uint256 priceScale = 10 ** uint256(quoteDecimals);
        uint256 maxUnit = type(uint256).max / (priceScale == 0 ? 1 : priceScale);
        if (maxUnit == 0) maxUnit = 1;
        unitPrice = bound(unitPrice, 1, maxUnit);

        Scale scale = harness.calcScale(baseDecimals, quoteDecimals, feedDecimals);

        uint256 got = harness.calcOutAmount(inAmount, unitPrice, scale, true);
        uint256 ref = emulateInverse(inAmount, baseDecimals, quoteDecimals, feedDecimals, unitPrice);
        assertEq(got, ref);
    }
}

