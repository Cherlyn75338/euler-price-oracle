// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {ScaleUtilsHarness} from "test/lib/ScaleUtilsHarness.sol";
import {ScaleUtils, Scale} from "src/lib/ScaleUtils.sol";

contract ScaleUtilsOverflowTest is Test {
    ScaleUtilsHarness harness;

    function setUp() public {
        harness = new ScaleUtilsHarness();
    }

    // POC: Forward path pre-multiplies priceScale * unitPrice in 256-bit and can overflow.
    function test_CalcOutAmount_Overflow_Forward() public {
        // priceScale = 10^38, feedScale = 10^0
        Scale scale = ScaleUtils.from(38, 0);
        uint256 inAmount = 1;
        uint256 unitPrice = type(uint256).max; // Maximal price to force overflow in priceScale * unitPrice

        vm.expectRevert();
        harness.calcOutAmount(inAmount, unitPrice, scale, false);
    }

    // POC: Inverse path pre-multiplies priceScale * unitPrice for denominator and can overflow.
    function test_CalcOutAmount_Overflow_Inverse() public {
        // priceScale = 10^38, feedScale = 10^0
        Scale scale = ScaleUtils.from(38, 0);
        uint256 inAmount = 1;
        uint256 unitPrice = type(uint256).max; // Maximal price to force overflow in priceScale * unitPrice (denominator)

        vm.expectRevert();
        harness.calcOutAmount(inAmount, unitPrice, scale, true);
    }
}

