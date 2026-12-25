// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.34;

import {PMath} from "../core/libraries/math/PMath.sol";

/// @dev netBurn > 0 is burn volume consuming the capacity, < 0 is credit banked by mints.
/// It decays toward zero at capacity per decay window.
/// netBurn never goes above capacity. Mints can take it below -capacity, and that extra credit
/// counts only in the transaction that minted it.
/// The stored value may stay below -capacity until the meter is next written. From the next
/// transaction on, availableBurn and the hooks read it as -capacity; getRateLimitData returns it as stored.
struct RateLimitData {
    // slot 0: written on every hook
    int224 netBurn;
    uint32 lastUpdated;
    // slot 1: governance only
    uint192 capacity;
    uint32 burnDecayWindow;
    uint32 mintDecayWindow;
}

using RateLimitLib for RateLimitData global;

library RateLimitLib {
    /// @dev amounts are in shares for a token meter, in 18-decimal USD when `isAggregate`
    error BurnLimitExceeded(address token, address account, uint256 requested, uint256 available, bool isAggregate);

    function recordMint(RateLimitData storage self, uint256 amount) internal {
        if (amount == 0) return;

        (int256 net,) = _settled(self);
        _store(self, net - PMath.Int(amount));
    }

    /// @dev `token` is the SY being burned, also for the aggregate meter
    function recordBurn(RateLimitData storage self, uint256 amount, address token, address account, bool isAggregate)
        internal
    {
        if (amount == 0) return;

        (int256 net, uint256 available) = _settled(self);
        require(amount <= available, BurnLimitExceeded(token, account, amount, available, isAggregate));
        _store(self, net + PMath.Int(amount));
    }

    function resetNetBurn(RateLimitData storage self) internal {
        _store(self, 0);
    }

    function setCapacity(RateLimitData storage self, uint192 capacity) internal {
        (int256 net,) = _settled(self);
        self.capacity = capacity;
        _store(self, PMath.clamp(net, -PMath.Int(capacity), PMath.Int(capacity)));
    }

    function setDecayWindow(RateLimitData storage self, uint32 burnDecayWindow, uint32 mintDecayWindow) internal {
        // book the decay accrued under the old windows before switching
        (int256 net,) = _settled(self);
        self.burnDecayWindow = burnDecayWindow;
        self.mintDecayWindow = mintDecayWindow;
        _store(self, net);
    }

    function availableBurn(RateLimitData storage self) internal view returns (uint256 available) {
        (, available) = _settled(self);
    }

    function _store(RateLimitData storage self, int256 net) private {
        self.netBurn = PMath.Int224(net);
        self.lastUpdated = uint32(block.timestamp);
        _openTxSession(self);
    }

    function _settled(RateLimitData storage self) private view returns (int256 net, uint256 available) {
        net = self.netBurn;
        int256 cap = PMath.Int(self.capacity);
        // credit past -cap is valid only in the tx that wrote it
        if (net < -cap && !_inTxSession(self)) net = -cap;

        uint256 window = net > 0 ? self.burnDecayWindow : self.mintDecayWindow;
        uint256 elapsed = block.timestamp - self.lastUpdated;
        if (window != 0 && elapsed != 0) {
            uint256 decay = uint256(self.capacity) * elapsed / window;
            uint256 magnitude = PMath.abs(net);
            int256 remaining = magnitude > decay ? PMath.Int(magnitude - decay) : int256(0);
            net = net > 0 ? remaining : -remaining;
        }
        available = PMath.Uint(cap - net);
    }

    /// @dev true once this tx has written the meter; set by `_store`, so reads do not open a session
    function _inTxSession(RateLimitData storage self) private view returns (bool res) {
        assembly ("memory-safe") {
            res := tload(self.slot)
        }
    }

    function _openTxSession(RateLimitData storage self) private {
        assembly ("memory-safe") {
            tstore(self.slot, 1)
        }
    }
}
