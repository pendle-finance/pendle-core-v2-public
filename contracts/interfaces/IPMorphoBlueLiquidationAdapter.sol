// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import {MorphoMarketId} from "../pt-looping/money-market/implementations/morpho/dependencies/IMorpho.sol";
import {IPTrustedRedeemer} from "./IPTrustedRedeemer.sol";

interface IPMorphoBlueLiquidationAdapter is IPTrustedRedeemer {
    struct LiquidateParams {
        MorphoMarketId id;
        address borrower;
        uint256 seizedAssets;
        uint256 repaidShares;
        //
        /// @notice Router calldata that swaps the seized PT to SY, with this adapter as the receiver.
        bytes ptToSyCalldata;
        address tokenOut;
        uint256 minTokenOut;
        //
        /// @notice Empty to skip `ptMorphoLiquidateCallback`.
        bytes liquidateCallbackData;
    }

    event Liquidate(
        MorphoMarketId indexed id, address indexed borrower, address indexed liquidator, uint256 netSyRedeemed
    );

    function MORPHO() external view returns (address);

    function ROUTER() external view returns (address);

    /// @notice Liquidates a Morpho position and redeems the seized PT on its burn quota, up to par. Sends `tokenOut`
    /// and any leftover PT and SY to the caller, calls it with `liquidateCallbackData`, then pulls the loan token.
    function liquidate(LiquidateParams calldata params) external returns (uint256 seizedPt, uint256 repaidAssets);

    /// @notice Morpho Blue liquidation callback. Morpho only.
    function onMorphoLiquidate(uint256 repaidAssets, bytes calldata data) external;

    /// @notice The limiter account that holds the burn quota of `borrower`'s position in Morpho market `id`.
    function positionAccount(MorphoMarketId id, address borrower) external pure returns (address);
}

interface IPMorphoBlueLiquidationAdapterCallback {
    /// @notice Called by the adapter on the liquidator after `netPtOut`, `netSyOut` and `netTokenOut` are sent to it,
    /// and before `repaidAssets` of the loan token is pulled from it.
    function ptMorphoLiquidateCallback(
        uint256 netPtOut,
        uint256 netSyOut,
        uint256 netTokenOut,
        uint256 repaidAssets,
        bytes calldata data
    ) external;
}
