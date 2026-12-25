// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {IPIntentFiller} from "./IPIntentFiller.sol";

/// @notice The intents, which the owner signs (EIP-712, in the domain of the intent executor). The executor
/// builds a fill message for each fill, and the checker signs the whole `multicall`. The owner does not
/// sign a fill message.
interface IPIntentExecutorEIP712Types {
    /// @notice The checker signs this struct for each `multicall`.
    struct Multicall {
        /// @notice The calls that `multicall` runs in order, as delegatecalls into the intent executor.
        bytes[] calls;
        /// @notice The last timestamp at which `multicall` can run.
        uint256 deadline;
    }

    /// @notice The header of each intent. `owner` signs the intent and holds the tokens. `salt` makes two
    /// equal intents different.
    /// `offchainMetadataHash` is `keccak256(offchainMetadata)`. The contract does not read the metadata.
    struct IntentHeader {
        address owner;
        uint256 expiry;
        uint256 salt;
        bytes32 offchainMetadataHash;
    }

    /// @notice Convert at most `maxAmountIn` of `tokenIn`, from the wallet of the owner, to `tokenOut`, to the
    /// wallet of the owner. The fills can be partial.
    struct ConvertIntent {
        IntentHeader header;
        address tokenIn;
        address tokenOut;
        uint248 maxAmountIn;
        /// @notice The min `amountOut / (amountIn - fee)` (WAD) of each fill.
        uint256 minRate;
    }
}

interface IPIntentExecutor is IPIntentExecutorEIP712Types {
    /// @notice One fill of a `ConvertIntent`. `amountIn` includes `fee`. The fee goes to the treasury, and
    /// `amountIn - fee` goes to the filler, which must send `tokenOut` to the owner in `fillCallback(fillerData)`.
    struct ConvertFill {
        uint256 amountIn;
        uint256 fee;
        uint256 minAmountOut;
        bytes fillerData;
    }

    enum IntentStatus {
        DEFAULT,
        APPROVED,
        TERMINATED
    }

    /// @notice `filled` is the sum of `amountIn` of the fills.
    struct IntentState {
        IntentStatus status;
        uint248 filled;
    }

    event SetExecutor(address indexed executor);

    event SetChecker(address indexed checker);

    event SetFiller(address indexed filler);

    event IntentApproved(address indexed intentOwner, bytes32 indexed intentHash);

    event IntentTerminated(address indexed intentOwner, bytes32 indexed intentHash);

    event ConvertFilled(
        address indexed intentOwner, bytes32 indexed intentHash, uint256 amountIn, uint256 fee, uint256 amountOut
    );

    function TREASURY() external view returns (address);

    function filler() external view returns (IPIntentFiller);

    function executor() external view returns (address);

    function checker() external view returns (address);

    function setFiller(address filler_) external;

    function intentState(address intentOwner, bytes32 intentHash)
        external
        view
        returns (IntentStatus status, uint248 filled);

    function multicall(Multicall memory multicall_, bytes calldata checkerSig) external returns (bytes[] memory results);

    function approveIntent(address intentOwner, bytes32 intentHash, bytes memory ownerSig) external;

    function terminateIntent(address intentOwner, bytes32 intentHash) external;

    function fillConvert(ConvertIntent memory intent, ConvertFill calldata fill) external;
}
