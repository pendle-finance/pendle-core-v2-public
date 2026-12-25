// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.34;

import {SYUtils} from "../../core/StandardizedYield/SYUtils.sol";
import {TokenHelper} from "../../core/libraries/TokenHelper.sol";
import {PMath} from "../../core/libraries/math/PMath.sol";
import {
    IPMorphoBlueLiquidationAdapter,
    IPMorphoBlueLiquidationAdapterCallback
} from "../../interfaces/IPMorphoBlueLiquidationAdapter.sol";
import {IPPrincipalToken} from "../../interfaces/IPPrincipalToken.sol";
import {IPYieldToken} from "../../interfaces/IPYieldToken.sol";
import {IStandardizedYield} from "../../interfaces/IStandardizedYield.sol";
import {
    IMorpho,
    MarketParams,
    MorphoMarketId
} from "../../pt-looping/money-market/implementations/morpho/dependencies/IMorpho.sol";
import {Address} from "@openzeppelin/contracts/utils/Address.sol";

contract MorphoBlueLiquidationAdapter is IPMorphoBlueLiquidationAdapter, TokenHelper {
    using Address for address;

    bytes32 private constant POSITION_SEED = keccak256("pendle.ratelimit.MorphoBluePosition");

    address public immutable MORPHO;
    address public immutable ROUTER;

    address private transient liquidator;
    address public transient burnAccount;

    modifier onlyMorpho() {
        require(msg.sender == MORPHO, "MBLA: not morpho");
        _;
    }

    modifier liquidating() {
        require(liquidator == address(0), "MBLA: liquidating");
        liquidator = msg.sender;
        _;
        liquidator = address(0);
    }

    constructor(address _MORPHO, address _ROUTER) {
        MORPHO = _MORPHO;
        ROUTER = _ROUTER;
    }

    function liquidate(LiquidateParams calldata params)
        external
        liquidating
        returns (uint256 seizedPt, uint256 repaidAssets)
    {
        MarketParams memory marketParams = IMorpho(MORPHO).idToMarketParams(params.id);
        uint256 ptBefore = _selfBalance(address(marketParams.collateralToken));

        // Morpho => This (seized PT), onMorphoLiquidate, This => Morpho (loan token)
        (seizedPt, repaidAssets) = IMorpho(MORPHO)
            .liquidate(
                marketParams,
                params.borrower,
                params.seizedAssets,
                params.repaidShares,
                abi.encode(params, marketParams, ptBefore)
            );
    }

    function onMorphoLiquidate(uint256 repaidAssets, bytes calldata data) external onlyMorpho {
        (LiquidateParams memory params, MarketParams memory marketParams, uint256 ptBefore) =
            abi.decode(data, (LiquidateParams, MarketParams, uint256));

        (address PT, address loanToken) = (address(marketParams.collateralToken), address(marketParams.loanToken));
        (address SY, address receiver) = (IPPrincipalToken(PT).SY(), liquidator);
        uint256 seizedPt = _selfBalance(PT) - ptBefore;

        // This => Router (PT), Router => This (SY)
        _swapPtForSy(PT, params.ptToSyCalldata);

        // redeem SY on the position's quota: SY => Liquidator (tokenOut)
        (uint256 netSyRedeemed, uint256 netTokenOut) = _redeemSyUpToPar(receiver, PT, SY, seizedPt, params);

        // This => Liquidator (all PT and SY left)
        (uint256 netPtOut, uint256 netSyOut) = (_selfBalance(PT), _selfBalance(SY));
        _transferOut(PT, receiver, netPtOut);
        _transferOut(SY, receiver, netSyOut);

        // callback to Liquidator
        _callbackIfNeeded(receiver, netPtOut, netSyOut, netTokenOut, repaidAssets, params.liquidateCallbackData);

        // Liquidator => This (loan token), pulled by Morpho on return
        _transferIn(loanToken, receiver, repaidAssets);
        _safeApproveInf(loanToken, MORPHO);

        emit Liquidate(params.id, params.borrower, receiver, netSyRedeemed);
    }

    function positionAccount(MorphoMarketId id, address borrower) public pure returns (address) {
        return address(uint160(uint256(keccak256(abi.encode(POSITION_SEED, id, borrower)))));
    }

    // ----------------- LIQUIDATION STEPS -----------------

    function _swapPtForSy(address PT, bytes memory ptToSyCalldata) internal {
        _safeApproveInf(PT, ROUTER);
        ROUTER.functionCall(ptToSyCalldata);
    }

    /// @dev redeems at most the par value of `seizedPt` on the position's quota
    function _redeemSyUpToPar(address receiver, address PT, address SY, uint256 seizedPt, LiquidateParams memory params)
        internal
        returns (uint256 netSyRedeemed, uint256 netTokenOut)
    {
        uint256 pyIndex = IPYieldToken(IPPrincipalToken(PT).YT()).pyIndexCurrent();
        netSyRedeemed = PMath.min(_selfBalance(SY), SYUtils.assetToSy(pyIndex, seizedPt));

        burnAccount = positionAccount(params.id, params.borrower);
        netTokenOut = IStandardizedYield(SY).redeem(receiver, netSyRedeemed, params.tokenOut, params.minTokenOut, false);
        burnAccount = address(0);
    }

    function _callbackIfNeeded(
        address receiver,
        uint256 netPtOut,
        uint256 netSyOut,
        uint256 netTokenOut,
        uint256 repaidAssets,
        bytes memory callback
    ) internal {
        if (callback.length > 0) {
            IPMorphoBlueLiquidationAdapterCallback(receiver)
                .ptMorphoLiquidateCallback(netPtOut, netSyOut, netTokenOut, repaidAssets, callback);
        }
    }
}
