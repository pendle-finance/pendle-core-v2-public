// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.30;

import {Errors} from "../core/libraries/Errors.sol";
import {IPIntentFiller} from "../interfaces/IPIntentFiller.sol";
import {Address} from "@openzeppelin/contracts/utils/Address.sol";

/// @notice Runs the calls of a fill. The executor builds the calls: they must convert the input token that
/// this contract holds and send the output token to the owner of the intent.
/// @dev No owner approves a token to this contract. Only the intent executor can call it, so a token that
/// stays here can leave only in a fill that the checker signed.
contract PendleIntentFiller is IPIntentFiller {
    struct Call {
        address target;
        bytes data;
    }

    address public immutable INTENT_EXECUTOR;

    constructor(address intentExecutor_) {
        INTENT_EXECUTOR = intentExecutor_;
    }

    /// @param data `abi.encode(Call[])`
    function fillCallback(bytes calldata data) external {
        if (msg.sender != INTENT_EXECUTOR) revert Errors.IntentUnauthorized();

        Call[] memory calls = abi.decode(data, (Call[]));
        for (uint256 i = 0; i < calls.length; ++i) {
            Address.functionCall(calls[i].target, calls[i].data);
        }
    }
}
