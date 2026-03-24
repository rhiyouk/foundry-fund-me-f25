// SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {FundMe} from "../../src/FundMe.sol";
import {DeployFundMe} from "../../script/DeployFundMe.s.sol";

contract FundMeTest is Test {
    FundMe fundMe;
    address USER = makeAddr("user");
    uint256 constant SEND_VALUE = 0.1 ether; // 1e17 == 0.1 ETH
    uint256 constant STARTING_BALANCE = 10 ether;
    uint256 constant GAS_PRICE = 1;

    function setUp() external {
        //fundMe = new FundMe(0x694AA1769357215DE4FAC081bf1f309aDC325306); // we don't care about the price feed for this test
        DeployFundMe deployFundMe = new DeployFundMe();
        fundMe = deployFundMe.run();
        vm.deal(USER, STARTING_BALANCE); // give the USER some ETH to work with
    }
    function testMinimumUsdIsFive() public {
        assertEq(fundMe.MINIMUM_USD(), 5e18);
    }

    function testOwnerIsMsgSender() public {
        console.log("Owner:", fundMe.getOwner());
        console.log("Msg Sender:", msg.sender);
        assertEq(fundMe.getOwner(), msg.sender); // the test contract is the owner of the fundMe contract
    }

    function testPriceFeedVersionIsAccurate() public {
        // we can't test the price feed version since we're passing in a dummy address, but we can at least test that the function exists and doesn't revert
        // assertEq(fundMe.getVersion(), 0); // the version should be 0 since we're passing in a dummy address
        if (block.chainid == 11155111) {
            uint256 version = fundMe.getVersion();
            console.log("Price Feed Version:", version);
            assertEq(version, 4); // the version should be 4 since we're passing in a dummy address
        } else if (block.chainid == 1) {
            uint256 version = fundMe.getVersion();
            console.log("Price Feed Version:", version);
            assertEq(version, 6); // the version should be 6 since we're passing in a dummy address
        }
    }

    function testFundFailsWithoutEnoughEth() public {
        vm.expectRevert(); //hey test, I expect the next line to revert
        fundMe.fund(); // we didn't send any ETH, so this should revert
        //fundMe.fund{value: 1e17}(); // 0.1 ETH is not enough to fund
    }

    function testFundUpdatesFundedDataStructure() public {
        vm.prank(USER); // the next line will be executed as if USER is calling it
        fundMe.fund{value: SEND_VALUE}(); // 0.1 ETH is enough to fund
        uint256 amountFunded = fundMe.getAddressToAmountFunded(USER);
        assertEq(amountFunded, SEND_VALUE);
    }

    function testAddsFunderToArrayOfFunders() public {
        vm.prank(USER);
        fundMe.fund{value: SEND_VALUE}();
        address funder = fundMe.getFunder(0);
        assertEq(funder, USER);
    }

    modifier funded() {
        vm.prank(USER);
        fundMe.fund{value: SEND_VALUE}();
        _;
    }

    function testOnlyOwnerCanWithdraw() public funded {
        vm.prank(USER);
        vm.expectRevert(); // we expect this to revert since we're not the owner
        fundMe.withdraw();
    }

    function testWithdrawWithASingleFunder() public funded {
        //Arrange
        uint256 startingOwnerBalance = fundMe.getOwner().balance;
        uint256 startingFundMeBalance = address(fundMe).balance;

        //Act
        vm.prank(fundMe.getOwner());
        fundMe.withdraw();

        //Assert
        uint256 endingOwnerBalance = fundMe.getOwner().balance;
        uint256 endingFundMeBalance = address(fundMe).balance;

        assertEq(endingFundMeBalance, 0);
        assertEq(
            endingOwnerBalance,
            startingOwnerBalance + startingFundMeBalance
        );
    }

    function testWithdrawWithMultipleFunders() public funded {
        //Arrange
        uint160 numberOfFunders = 10;
        uint160 startingFunderIndex = 1; // we already have one funder from the funded modifier, so we start at index 1

        for (uint160 i = startingFunderIndex; i <= numberOfFunders; i++) {
            // vm,prank new address
            // vm.deal new address some ETH
            hoax(address(i), SEND_VALUE); // this is a combination of vm.prank and vm.deal, it sets the msg.sender to the new address and gives it some ETH
            fundMe.fund{value: SEND_VALUE}();
        }

        uint256 startingOwnerBalance = fundMe.getOwner().balance;
        uint256 startingFundMeBalance = address(fundMe).balance;

        //Act
        vm.startPrank(fundMe.getOwner());
        fundMe.withdraw();
        vm.stopPrank();

        //Assert
        assert(address(fundMe).balance == 0);
        assert(
            fundMe.getOwner().balance ==
                startingOwnerBalance + startingFundMeBalance
        );
    }

    function testWithdrawWithMultipleFundersCheaper() public funded {
        //Arrange
        uint160 numberOfFunders = 10;
        uint160 startingFunderIndex = 1; // we already have one funder from the funded modifier, so we start at index 1

        for (uint160 i = startingFunderIndex; i <= numberOfFunders; i++) {
            // vm,prank new address
            // vm.deal new address some ETH
            hoax(address(i), SEND_VALUE); // this is a combination of vm.prank and vm.deal, it sets the msg.sender to the new address and gives it some ETH
            fundMe.fund{value: SEND_VALUE}();
        }

        uint256 startingOwnerBalance = fundMe.getOwner().balance;
        uint256 startingFundMeBalance = address(fundMe).balance;

        //Act
        vm.startPrank(fundMe.getOwner());
        fundMe.cheaperWithdraw();
        vm.stopPrank();

        //Assert
        assert(address(fundMe).balance == 0);
        assert(
            fundMe.getOwner().balance ==
                startingOwnerBalance + startingFundMeBalance
        );
    }

}
