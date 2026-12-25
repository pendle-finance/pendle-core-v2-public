# @pendle/core-v2

## 6.14.1

### Patch Changes

- c109a36: deployment(mantle): update BalanceReader

## 6.14.0

### Minor Changes

- 17e37b9: feat(intent): add `PendleIntentExecutor` and `PendleIntentFiller`, with the convert intent

  - The owner approves tokens to the intent executor and signs a `ConvertIntent`. The executor fills it through `multicall`, which the checker signs (EIP-712 `Multicall(bytes[] calls,uint256 deadline)`).
  - `fillConvert` sends `fee` to the treasury and the rest to the filler, which sends `tokenOut` to the owner. The increase of the owner's `tokenOut` balance must meet `minAmountOut` and `minRate`.

- 6a06764: feat(PTLooper): `swapBridgeWithdrawAll` can swap the box's PT in place of its debt token

  - New field `SwapBridgeWithdrawAllMessage.usePtIn`, after `owner`. true: the swap takes the box's whole PT balance on this chain. false: its whole debt token balance, as before. The executor picks it; the owner's request does not change.
  - When the token out is the SY's underlying, the swap goes PT → underlying in one step, in place of PT → debt token → underlying.
  - When the token out is the PT itself and `usePtIn` is true, there is no swap: the box sends its PT as is.
  - The token not swapped stays in the box, unless it is the token out.
  - The message's ABI and EIP-712 type string change: `SwapBridgeWithdrawAllMessage(address owner,bool usePtIn,BoxApprovedCall swap,uint256 minSwapRate,BridgeData bridge,bytes postStateCheckData)`. The request types and request hashes do not change.

### Patch Changes

- bf87122: fix(RateLimitLib): mint credit past `-capacity` now counts for burns in the same transaction, so a deposit and redeem in one transaction no longer use up the meter. A later transaction still reads the meter as `-capacity`. `getRateLimitData` can return a `netBurn` below `-capacity` until the meter is next written

## 6.13.0

### Minor Changes

- 8072cb7: feat(PTLooping)!: Request life cycle with an executor and a checker, and a Morpho flash loan

  - The executor sends `execute(execution, checkerSig)`, which runs `execution.calls` as delegatecalls into the looper. The checker signs `Execution(bytes[] calls,uint256 deadline)` (EIP-712), with `calls` hashed as a standard EIP-712 `bytes[]`: the `keccak256` of the concatenated `keccak256` of each call. There is no nonce: a signed execution can run again until its deadline. The executor functions run only inside `execute`.
  - In an `eth_call` with a zero `tx.origin`, `execute` runs the calls with no signature or deadline (a simulation), and returns the results.
  - `checker` and `setChecker` replace `proposer` and `setProposer`. The entry points take `(message, request)` with no signatures. `BoxPermit`, `proposerNonce` and `userRequest` are removed.
  - `approveRequest(owner, requestHash, ownerSig)` (the owner, or the executor with the owner's signature) replaces `preApproveRequest`. `terminateRequest(owner, requestHash)` (the owner, or the executor) replaces `terminateSession`. The statuses are `DEFAULT`, `APPROVED` and `TERMINATED`. A request runs many iterations until its expiry. `IncreasePositionMessage.swapInitToken` selects the input token.
  - The owner limits are request fields: `initMinToPtSwapRate`, `minDebtToPtSwapRate` and `minPtToDebtSwapRate`. Each message has `minSwapRate`. The swap must meet the higher of the two rates.
  - `RequestHeader` signs `offchainMetadataHash` in place of `offchainMetadata`.
  - Morpho flash loan for an increase or a decrease in one transaction (`flashAmount` in the messages).
  - `settleBox(owner, boxId, repayDebt, lendPt, tokensToOwner)`: the executor repays, lends, and sends the tokens of a box to its owner. It needs no request.
  - Removed: `claimMMRewards` and the money market `claimRewards`; the `hashRaw` and `hashTyped` getters (calculate the EIP-712 hashes off-chain).
  - Money markets: the looper emits the money market events. `lend`, `borrow`, `repay` and `withdraw` return only the actual amount. A `withdraw` of an amount that is not zero from an empty position reverts.
  - Gas: constant EIP-712 name and version; in-place EIP-712 hashing; no box call for a zero-amount withdraw; no oracle read when a decrease leaves no debt.
  - `PostPtLoopStateChecker.check(ctx, data)` takes the `MarketCtx` of the looper in place of the box; the checker has no constructor argument.

- 9095303: feat: PendleRateLimiter and PendleTokenPriceRegistry. The router marks its SY redeems with `SyRedeemerContext`, and `ActionMiscV3` adds `requestBurnQuota` and `burnAccount`.

### Patch Changes

- 525e245: feat(PendleGovernanceProxy): a selector admin passes `aggregateWithScopedAccess` for its selectors on any target, with no `modifyScopedAccess` call first
- 9095303: feat(PendleMultiTokenMerkleDistributor): add a setter role for `setMerkleRoot`, and an owner `withdraw`
- e0020b0: feat(PendleSwap): add REFUND_RECEIVER
- 9095303: feat(PTLooperBase): `execute` requires the executor and the checker to be EOAs

## 6.12.0

### Minor Changes

- fe79bfa: feat(PendleSwap): add `SwapType.ZEROX` with an on-chain scaled minimum output; drop Odos support (`SwapType.ODOS` is now `RESERVE_1`)
- 2a3b3de: feat(PTLooping): `preApproveRequest`
- 2a3b3de: feat(PTLooping): redeemPY path in decreaseLoopPosition

## 6.11.0

### Minor Changes

- 3bb1bc0: deployment: robinhood core deployment
