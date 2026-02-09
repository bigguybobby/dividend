// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Dividend — ERC20 with automatic ETH dividend distribution
contract Dividend {
    string public name;
    string public symbol;
    uint8 public constant decimals = 18;
    uint256 public totalSupply;
    address public owner;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    uint256 internal magnifiedDividendPerShare;
    uint256 internal constant MAGNITUDE = 2**128;
    mapping(address => int256) internal magnifiedDividendCorrections;
    mapping(address => uint256) internal withdrawnDividends;
    uint256 public totalDistributed;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event DividendsDistributed(address indexed from, uint256 amount);
    event DividendWithdrawn(address indexed to, uint256 amount);

    modifier onlyOwner() { require(msg.sender == owner, "not owner"); _; }

    constructor(string memory _name, string memory _symbol, uint256 _supply) {
        require(bytes(_name).length > 0, "empty name");
        require(_supply > 0, "zero supply");
        name = _name;
        symbol = _symbol;
        owner = msg.sender;
        totalSupply = _supply;
        balanceOf[msg.sender] = _supply;
        emit Transfer(address(0), msg.sender, _supply);
    }

    /// @notice Send ETH to distribute dividends
    receive() external payable {
        require(msg.value > 0, "zero value");
        require(totalSupply > 0, "no holders");
        magnifiedDividendPerShare += (msg.value * MAGNITUDE) / totalSupply;
        totalDistributed += msg.value;
        emit DividendsDistributed(msg.sender, msg.value);
    }

    function approve(address s, uint256 a) external returns (bool) {
        allowance[msg.sender][s] = a;
        emit Approval(msg.sender, s, a);
        return true;
    }

    function transfer(address to, uint256 a) external returns (bool) {
        _transfer(msg.sender, to, a);
        return true;
    }

    function transferFrom(address f, address t, uint256 a) external returns (bool) {
        if (allowance[f][msg.sender] != type(uint256).max) {
            require(allowance[f][msg.sender] >= a, "allowance");
            allowance[f][msg.sender] -= a;
        }
        _transfer(f, t, a);
        return true;
    }

    function withdrawDividend() external {
        uint256 dividend = withdrawableDividendOf(msg.sender);
        require(dividend > 0, "no dividends");
        withdrawnDividends[msg.sender] += dividend;
        (bool ok,) = msg.sender.call{value: dividend}("");
        require(ok, "transfer failed");
        emit DividendWithdrawn(msg.sender, dividend);
    }

    function withdrawableDividendOf(address _user) public view returns (uint256) {
        return uint256(int256(magnifiedDividendPerShare * balanceOf[_user]) + magnifiedDividendCorrections[_user]) / MAGNITUDE - withdrawnDividends[_user];
    }

    function withdrawnDividendOf(address _user) external view returns (uint256) {
        return withdrawnDividends[_user];
    }

    function accumulativeDividendOf(address _user) external view returns (uint256) {
        return uint256(int256(magnifiedDividendPerShare * balanceOf[_user]) + magnifiedDividendCorrections[_user]) / MAGNITUDE;
    }

    function _transfer(address from, address to, uint256 amount) internal {
        require(to != address(0), "zero recipient");
        require(balanceOf[from] >= amount, "insufficient");
        balanceOf[from] -= amount;
        balanceOf[to] += amount;

        magnifiedDividendCorrections[from] += int256(magnifiedDividendPerShare * amount);
        magnifiedDividendCorrections[to] -= int256(magnifiedDividendPerShare * amount);

        emit Transfer(from, to, amount);
    }
}
