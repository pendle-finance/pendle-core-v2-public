import '@typechain/hardhat';
import 'hardhat-contract-sizer';
import { HardhatUserConfig } from 'hardhat/types';

const VER = '0.8.34';

function viaIR(version: string, runs: number) {
    return {
        version,
        settings: {
            optimizer: {
                enabled: true,
                runs: runs,
            },
            evmVersion: 'cancun',
            viaIR: true,
        },
    };
}

const config: HardhatUserConfig = {
    paths: {
        sources: './contracts',
        tests: './test',
        artifacts: './build/artifacts',
        cache: './build/cache',
    },
    solidity: {
        compilers: [
            {
                version: VER,
                settings: {
                    optimizer: {
                        enabled: true,
                        runs: 0,
                    },
                    evmVersion: 'cancun',
                },
            },
        ],
        overrides: {
            'contracts/router/ActionAddRemoveLiqV3.sol': viaIR(VER, 9500),
            'contracts/router/ActionMiscV3.sol': viaIR(VER, 1000000),
            'contracts/router/ActionSimple.sol': viaIR(VER, 1000000),
            'contracts/router/ActionSwapPTV3.sol': viaIR(VER, 1000000),
            'contracts/router/ActionSwapYTV3.sol': viaIR(VER, 1000000),
            'contracts/router/ActionCallbackV3.sol': viaIR(VER, 1000000),
            'contracts/router/PendleRouterV3.sol': viaIR(VER, 1000000),
            'contracts/limit/PendleLimitRouter.sol': viaIR(VER, 1000000),
            'contracts/cross-chain/factory/PendleBridgePTFactory.sol': viaIR(VER, 1000000),
            'contracts/oracles/factory/PendleChainlinkOracleFactory.sol': viaIR(
                VER,
                35000,
            ),
            'contracts/pt-looping/PendlePTLooper.sol': viaIR(VER, 1000000),
            'contracts/pt-looping/loop-position-box/LoopPositionBoxFactory.sol': viaIR(VER, 1000000),
            'contracts/rate-limit/adapters/MorphoBlueLiquidationAdapter.sol': viaIR(VER, 1000000),
        },
    },
    contractSizer: {
        disambiguatePaths: false,
        runOnCompile: false,
        strict: true,
        only: [],
    },
};

export default config;
