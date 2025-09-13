// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {EulerRouter} from "src/EulerRouter.sol";
import {Errors} from "src/lib/Errors.sol";
import {StubPriceOracle} from "test/adapter/StubPriceOracle.sol";

contract EulerRouterCycleTest is Test {
    address GOVERNOR = address(0xBEEF);
    EulerRouter router;

    // Minimal ERC4626 stub with settable asset and linear rate
    contract VaultStub {
        address public asset;
        uint256 public rate = 1e18;
        constructor(address _asset) { asset = _asset; }
        function setAsset(address _asset) external { asset = _asset; }
        function setRate(uint256 _rate) external { rate = _rate; }
        function convertToAssets(uint256 shares) external view returns (uint256) { return shares * rate / 1e18; }
    }

    function setUp() public {
        // Minimal EVC: pass a non-zero address; actual guard checks exercised in other tests
        router = new EulerRouter(address(1), GOVERNOR);
        vm.startPrank(GOVERNOR);
    }

    function test_POC_VaultCycle_RevertsDueToRecursionDepth() public {
        // Create two vaults that resolve to each other: A.asset() = address(B), B.asset() = address(A)
        VaultStub vaultA = new VaultStub(address(0));
        VaultStub vaultB = new VaultStub(address(vaultA));
        vaultA.setAsset(address(vaultB));

        // Configure resolved vaults
        router.govSetResolvedVault(address(vaultA), true);
        router.govSetResolvedVault(address(vaultB), true);

        // Request a quote from vaultA to an unrelated token; recursion toggles between A and B forever.
        address quote = makeAddr("QUOTE");
        vm.expectRevert();
        router.getQuote(1e18, address(vaultA), quote);
    }
}

