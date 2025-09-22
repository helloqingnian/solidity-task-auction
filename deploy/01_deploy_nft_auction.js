const { deployContract, upgrades } = require("hardhat");

const fs = require("fs")
const path = require("path")

module.exports = async ({ getNamedAccounts, deployments }) => {
  const { save } = deployments;   
  const { deployer } = await getNamedAccounts();

  console.log("部署用户地址： ", deployer)
  const NftAuction = await ethers.getContractFactory("NftAuction");

  const nftAuctionProxy = await upgrades.deployProxy(NftAuction,[],{
    initializer: "initialize",
  })

  await nftAuctionProxy.waitForDeployment();
  const proxyAddress = await nftAuctionProxy.getAddress();
  const implAddress = await upgrades.erc1967.getImplementationAddress(proxyAddress)
  console.log("代理合约地址： ", proxyAddress)
  console.log("实现合约地址： ", implAddress)

  const storePath = path.resolve(__dirname, "./.cache/proxyNfttAuction.json")

  fs.writeFileSync(
    storePath,
    JSON.stringify({
        proxyAddress,
        implAddress,
        abi: NftAuction.interface.format("json"),
    })
  )

    await save("NftAuctionProxy", {
        abi: NftAuction.interface.format("json"),
        address: proxyAddress,
    })

//   const nftAuction = 

// //   const nftAuction = 
//   await deploy("MyContract", {
//     from: deployer,
//     args: ["hello"],
//     log: true,
//   });
}
//   console.log("NftAuction deployed to:", nftAuction.address);
module.exports.tags = ["deployNftAuction"];
