// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

interface IPIntentFiller {
    /// @notice The intent executor sent the input token of a fill to this contract. This contract must send
    /// the output token to the owner of the intent before it returns.
    function fillCallback(bytes calldata data) external;
}
