// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.30;

import {Errors} from "../core/libraries/Errors.sol";
import {PMath} from "../core/libraries/math/PMath.sol";
import {IntentEIP712TypesEncodeDataLib} from "./IntentEIP712TypesEncodeDataLib.sol";
import {IntentExecutorBase} from "./IntentExecutorBase.sol";

/// @notice Owners approve their tokens to this contract and sign intents. Each intent type has a signed
/// struct, a `_hashTyped` and a fill function here; the rest is in `IntentExecutorBase`.
/// @dev This contract holds the allowances of all owners. It must not make a call that the executor
/// selects freely: it moves the token of the intent from the owner of the intent to the treasury and the
/// filler, and calls `fillCallback` of that filler, which has no allowance of an owner. The contract owner sets
/// the filler.
contract PendleIntentExecutor is IntentExecutorBase {
    using IntentEIP712TypesEncodeDataLib for *;
    constructor(address treasury_) IntentExecutorBase(treasury_) {}

    function _hashTyped(ConvertIntent memory intent) internal view returns (bytes32) {
        return _hashTypedDataV4(intent.encodeData());
    }

    function fillConvert(ConvertIntent memory intent, ConvertFill calldata fill) external onlyExecutor {
        address intentOwner = intent.header.owner;
        bytes32 intentHash = _hashTyped(intent);
        // Read before the pull: if `tokenIn == tokenOut`, the filler must also return the pulled amount.
        uint256 preBalance = _balanceOf(intentOwner, intent.tokenOut);
        uint256 netIn = _pullInput({
            intentHash: intentHash,
            header: intent.header,
            token: intent.tokenIn,
            amountIn: fill.amountIn,
            fee: fill.fee,
            maxAmount: intent.maxAmountIn
        });
        filler.fillCallback(fill.fillerData);

        uint256 amountOut = _balanceOf(intentOwner, intent.tokenOut) - preBalance;
        if (amountOut < fill.minAmountOut || amountOut * PMath.ONE < intent.minRate * netIn) {
            revert Errors.IntentInsufficientOut();
        }

        emit ConvertFilled(intentOwner, intentHash, fill.amountIn, fill.fee, amountOut);
    }
}
