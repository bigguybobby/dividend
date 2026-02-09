// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/Dividend.sol";

contract DividendTest is Test {
    Dividend tk;
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address admin;

    function setUp() public {
        admin = address(this);
        tk = new Dividend("DivToken", "DIV", 1_000_000e18);
        // Give alice 40%, bob 10%, admin keeps 50%
        tk.transfer(alice, 400_000e18);
        tk.transfer(bob, 100_000e18);
    }

    // ─── Constructor ─────────────────────────────────────────────────
    function test_constructor() public view {
        assertEq(tk.totalSupply(), 1_000_000e18);
        assertEq(tk.balanceOf(admin), 500_000e18);
    }
    function test_constructor_emptyName() public { vm.expectRevert("empty name"); new Dividend("", "X", 100); }
    function test_constructor_zeroSupply() public { vm.expectRevert("zero supply"); new Dividend("X", "X", 0); }

    // ─── ERC20 ───────────────────────────────────────────────────────
    function test_transfer() public { tk.transfer(alice, 1000e18); assertEq(tk.balanceOf(alice), 401_000e18); }
    function test_transfer_zero_recipient() public { vm.expectRevert("zero recipient"); tk.transfer(address(0), 1); }
    function test_transfer_insufficient() public { vm.prank(bob); vm.expectRevert("insufficient"); tk.transfer(alice, 999_999e18); }
    function test_approve_transferFrom() public {
        tk.approve(alice, 1000e18);
        vm.prank(alice); tk.transferFrom(admin, bob, 1000e18);
        assertEq(tk.balanceOf(bob), 101_000e18);
    }

    // ─── Dividends ───────────────────────────────────────────────────
    function test_distribute() public {
        (bool ok,) = address(tk).call{value: 10 ether}("");
        assertTrue(ok);
        assertEq(tk.totalDistributed(), 10 ether);
    }

    function test_withdrawDividend() public {
        // Distribute 10 ETH
        (bool ok,) = address(tk).call{value: 10 ether}("");
        assertTrue(ok);

        // Admin has 50% → ~5 ETH
        uint256 div = tk.withdrawableDividendOf(admin);
        assertApproxEqAbs(div, 5 ether, 2);

        uint256 bal = admin.balance;
        tk.withdrawDividend();
        assertApproxEqAbs(admin.balance, bal + 5 ether, 2);
    }

    function test_withdrawDividend_alice() public {
        (bool ok,) = address(tk).call{value: 10 ether}("");
        assertTrue(ok);
        // Alice has 40% → 4 ETH
        assertApproxEqAbs(tk.withdrawableDividendOf(alice), 4 ether, 2);
        vm.prank(alice); tk.withdrawDividend();
    }

    function test_withdrawDividend_bob() public {
        (bool ok,) = address(tk).call{value: 10 ether}("");
        assertTrue(ok);
        // Bob has 10% → 1 ETH
        assertApproxEqAbs(tk.withdrawableDividendOf(bob), 1 ether, 2);
    }

    function test_withdraw_noDividends() public {
        vm.prank(alice); vm.expectRevert("no dividends"); tk.withdrawDividend();
    }

    function test_dividend_afterTransfer() public {
        // Distribute 10 ETH
        (bool ok,) = address(tk).call{value: 10 ether}("");
        assertTrue(ok);

        // Admin withdraws 5 ETH
        tk.withdrawDividend();

        // Admin transfers all to alice
        tk.transfer(alice, 500_000e18);

        // Distribute another 10 ETH
        (ok,) = address(tk).call{value: 10 ether}("");
        assertTrue(ok);

        // Alice now has 90% of supply → 9 ETH from second distribution + 4 from first
        uint256 aliceDiv = tk.withdrawableDividendOf(alice);
        assertApproxEqAbs(aliceDiv, 13 ether, 2);
    }

    function test_multipleDistributions() public {
        (bool ok,) = address(tk).call{value: 5 ether}("");
        assertTrue(ok);
        (ok,) = address(tk).call{value: 5 ether}("");
        assertTrue(ok);
        assertApproxEqAbs(tk.withdrawableDividendOf(admin), 5 ether, 2);
        assertEq(tk.totalDistributed(), 10 ether);
    }

    function test_accumulativeDividendOf() public {
        (bool ok,) = address(tk).call{value: 10 ether}("");
        assertTrue(ok);
        assertApproxEqAbs(tk.accumulativeDividendOf(admin), 5 ether, 2);
        tk.withdrawDividend();
        assertApproxEqAbs(tk.accumulativeDividendOf(admin), 5 ether, 2); // same after withdraw
        assertApproxEqAbs(tk.withdrawnDividendOf(admin), 5 ether, 2);
    }

    function test_withdrawableDividendOf_zero() public view {
        assertEq(tk.withdrawableDividendOf(address(0xDEAD)), 0);
    }

    receive() external payable {}
}
