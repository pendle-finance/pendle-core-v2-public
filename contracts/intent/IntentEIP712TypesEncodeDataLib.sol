// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.30;

/* GENERATED FILE. DO NOT EDIT DIRECTLY.
FOUNDRY_PROFILE=v2-script forge script script/GenEIP712.sol -- './contracts/interfaces/IPIntentExecutor.sol' 'IPIntentExecutorEIP712Types' '[]' './contracts/intent/IntentEIP712TypesEncodeDataLib.sol'
*/

import {IPIntentExecutorEIP712Types} from "./../interfaces/IPIntentExecutor.sol";

/// @notice Generate EIP712 `encodeData` function for types in IPIntentExecutorEIP712Types based on specification:
/// https://eips.ethereum.org/EIPS/eip-712#definition-of-encodedata
/// @dev tempReplaceMem for typeHash is ALWAYS written after the other replacements, because of out-of-region memory write.
// forgefmt: disable-next-item
library IntentEIP712TypesEncodeDataLib {
    // IPIntentExecutor.sol > IPIntentExecutorEIP712Types > Multicall
    function encodeData(IPIntentExecutorEIP712Types.Multicall memory data) internal pure
        tempReplaceMem(_mPos(data), 0, encodeData(data.calls))
        /* TypeHash calculation: keccak256(
            "Multicall(bytes[] calls,uint256 deadline)" 
        ); */
        tempReplaceMem(_mPos(data), -32, 0xbd1c8deff5ce1e42e2101ae98f3ae88120a8e53871ccf94aba2579a61b7e992b)
        returns (bytes32 res)
    {
        assembly { res := keccak256(sub(data, 32), 96) }
    }
    
    function _mPos(IPIntentExecutorEIP712Types.Multicall memory data) private pure returns (bytes32 res) {
        assembly { res := data }
    }
    
    // IPIntentExecutor.sol > IPIntentExecutorEIP712Types > IntentHeader
    function encodeData(IPIntentExecutorEIP712Types.IntentHeader memory data) internal pure
        /* TypeHash calculation: keccak256(
            "IntentHeader(address owner,uint256 expiry,uint256 salt,bytes32 offchainMetadataHash)" 
        ); */
        tempReplaceMem(_mPos(data), -32, 0xbac7e4da6c58fea221030c7d8674ddbc5f5767c005c0054e740ea98f23701887)
        returns (bytes32 res)
    {
        assembly { res := keccak256(sub(data, 32), 160) }
    }
    
    function _mPos(IPIntentExecutorEIP712Types.IntentHeader memory data) private pure returns (bytes32 res) {
        assembly { res := data }
    }
    
    // IPIntentExecutor.sol > IPIntentExecutorEIP712Types > ConvertIntent
    function encodeData(IPIntentExecutorEIP712Types.ConvertIntent memory data) internal pure
        tempReplaceMem(_mPos(data), 0, encodeData(data.header))
        /* TypeHash calculation: keccak256(
            "ConvertIntent(IntentHeader header,address tokenIn,address tokenOut,uint248 maxAmountIn,uint256 minRate)" 
            "IntentHeader(address owner,uint256 expiry,uint256 salt,bytes32 offchainMetadataHash)" 
        ); */
        tempReplaceMem(_mPos(data), -32, 0xcd46cff54b53ad7a315244fcb5c45350cca166a609ea8d0978c5f9a43886f3a1)
        returns (bytes32 res)
    {
        assembly { res := keccak256(sub(data, 32), 192) }
    }
    
    function _mPos(IPIntentExecutorEIP712Types.ConvertIntent memory data) private pure returns (bytes32 res) {
        assembly { res := data }
    }
    
    function encodeData(bytes memory data) internal pure returns (bytes32 res) {
        assembly { res := keccak256(add(data, 32), mload(data)) }
    }
    
    function encodeData(bytes[] memory data) internal pure returns (bytes32 res) {
        uint256 n = data.length;
        bytes32[] memory encodedData = new bytes32[](n);
        for (uint256 i = 0; i < n; ++i) encodedData[i] = encodeData(data[i]);
        assembly { res := keccak256(add(encodedData, 32), shl(5, n)) }
    }
    
    // ========== Helper functions ==========
    
    modifier tempReplaceMem(bytes32 mPos, int256 ofs, bytes32 val) {
        bytes32 temp;
        assembly { temp := mload(add(mPos, ofs)) mstore(add(mPos, ofs), val) }
        _;
        assembly { mstore(add(mPos, ofs), temp) }
    }
}
