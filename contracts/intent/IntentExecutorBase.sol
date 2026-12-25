// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.30;

import {BoringOwnableUpgradeableV2} from "../core/libraries/BoringOwnableUpgradeableV2.sol";
import {Errors} from "../core/libraries/Errors.sol";
import {TokenHelper} from "../core/libraries/TokenHelper.sol";
import {IPIntentExecutor} from "../interfaces/IPIntentExecutor.sol";
import {IPIntentFiller} from "../interfaces/IPIntentFiller.sol";
import {IntentEIP712TypesEncodeDataLib} from "./IntentEIP712TypesEncodeDataLib.sol";
import {EIP712Upgradeable} from "@openzeppelin/contracts-upgradeable/utils/cryptography/EIP712Upgradeable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Address} from "@openzeppelin/contracts/utils/Address.sol";
import {SignatureChecker} from "@openzeppelin/contracts/utils/cryptography/SignatureChecker.sol";

/// @notice Shared by all intent types. Except an approval by the owner, each state change runs in a
/// `multicall` that the executor sends and the checker signs.
abstract contract IntentExecutorBase is IPIntentExecutor, EIP712Upgradeable, BoringOwnableUpgradeableV2, TokenHelper {
    using IntentEIP712TypesEncodeDataLib for *;

    address public immutable TREASURY;

    address private immutable _SELF = address(this);

    bool private transient _inMulticall;

    address public executor;
    address public checker;
    IPIntentFiller public filler;
    mapping(address intentOwner => mapping(bytes32 intentHash => IntentState)) public intentState;

    constructor(address treasury_) {
        _disableInitializers();
        TREASURY = treasury_;
    }

    function initialize(address _owner) external initializer {
        __EIP712_init(_EIP712Name(), _EIP712Version());
        __BoringOwnableV2_init(_owner);
    }

    /// @dev Constants: no storage read of the name and the version in `_hashTypedDataV4`.
    function _EIP712Name() internal pure override returns (string memory) {
        return "Pendle Intent Executor";
    }

    function _EIP712Version() internal pure override returns (string memory) {
        return "1";
    }

    // ========== Multicall ==========
    //
    // The executor sends `multicall` with the checker's signature. Each call is a delegatecall into the
    // implementation, so `msg.sender` stays the executor. `onlyExecutor` passes only in `multicall`; a call
    // from a contract that this contract calls during the multicall (the filler, a token) reverts, as its
    // `msg.sender` is not the executor.
    //
    // The executor and the checker must be EOAs, with no code (an EIP-7702 delegation is code). An executor
    // with code can call a fill function again from a call of the filler: that fill has no checker signature,
    // and its output counts in the output of the outer fill. A checker with code signs through ERC-1271.

    /// @dev A transaction never has a zero `tx.origin`, so the checks are skipped only in a simulation.
    function multicall(Multicall memory multicall_, bytes calldata checkerSig)
        external
        returns (bytes[] memory results)
    {
        if (tx.origin != address(0)) {
            address checker_ = checker;
            if (msg.sender != executor) revert Errors.IntentUnauthorized();
            if (msg.sender.code.length != 0) revert Errors.IntentNonEOA();
            if (checker_.code.length != 0) revert Errors.IntentNonEOA();
            if (multicall_.deadline < block.timestamp) revert Errors.IntentMulticallExpired(); // forge-lint: disable-line(block-timestamp)
            if (!SignatureChecker.isValidSignatureNow(checker_, _hashMulticall(multicall_), checkerSig)) {
                revert Errors.IntentInvalidSignature();
            }
        }

        bytes[] memory calls = multicall_.calls;
        results = new bytes[](calls.length);
        _inMulticall = true;
        for (uint256 i = 0; i < calls.length; ++i) {
            results[i] = Address.functionDelegateCall(_SELF, calls[i]);
        }
        _inMulticall = false;
    }

    /// @dev A simulation (`tx.origin == 0`) passes with any caller.
    function _checkExecutor() internal view {
        if (!_inMulticall || (msg.sender != executor && tx.origin != address(0))) {
            revert Errors.IntentUnauthorized();
        }
    }

    modifier onlyExecutor() {
        _checkExecutor();
        _;
    }

    function setExecutor(address executor_) external onlyOwner {
        executor = executor_;
        emit SetExecutor(executor_);
    }

    function setChecker(address checker_) external onlyOwner {
        checker = checker_;
        emit SetChecker(checker_);
    }

    /// @dev The filler holds no token and no allowance between fills, so the owner can replace it at any time.
    function setFiller(address filler_) external onlyOwner {
        filler = IPIntentFiller(filler_);
        emit SetFiller(filler_);
    }

    function _hashMulticall(Multicall memory multicall_) internal view returns (bytes32) {
        return _hashTypedDataV4(multicall_.encodeData());
    }

    function approveIntent(address intentOwner, bytes32 intentHash, bytes memory ownerSig) external {
        if (msg.sender != intentOwner) {
            _checkExecutor();
            if (!SignatureChecker.isValidSignatureNow(intentOwner, intentHash, ownerSig)) {
                revert Errors.IntentInvalidSignature();
            }
        }
        IntentState storage state = intentState[intentOwner][intentHash];
        if (state.status != IntentStatus.DEFAULT) revert Errors.IntentInvalidStatus();
        state.status = IntentStatus.APPROVED;
        emit IntentApproved(intentOwner, intentHash);
    }

    function terminateIntent(address intentOwner, bytes32 intentHash) external onlyExecutor {
        intentState[intentOwner][intentHash].status = IntentStatus.TERMINATED;
        emit IntentTerminated(intentOwner, intentHash);
    }

    function _pullInput(
        bytes32 intentHash,
        IntentHeader memory header,
        address token,
        uint256 amountIn,
        uint256 fee,
        uint248 maxAmount
    ) internal returns (uint256 netIn) {
        IntentState storage state = intentState[header.owner][intentHash];
        if (header.expiry < block.timestamp) revert Errors.IntentExpired(); // forge-lint: disable-line(block-timestamp)
        if (state.status != IntentStatus.APPROVED) revert Errors.IntentInvalidStatus();

        uint256 filled = state.filled + amountIn;
        if (filled > maxAmount) revert Errors.IntentOverfilled();
        state.filled = uint248(filled);

        netIn = amountIn - fee;
        _transferFrom(IERC20(token), header.owner, TREASURY, fee);
        _transferFrom(IERC20(token), header.owner, address(filler), netIn);
    }
}
