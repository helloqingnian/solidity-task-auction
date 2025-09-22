const { ethers, deployments } = require("hardhat");
const { expect } = require("chai");

describe("NftAuctionV2", async() => {

    it("Should create an auction", async function () {
        //部署业务合约
        await deployments.fixture(["deployNftAuction"]);

        const nftAuctionProxy = await deployments.get("NftAuctionProxy");

        //调用createAuction方法创建拍卖
        const nftAuction = await ethers.getContractAt("NftAuction", nftAuctionProxy.address);

        await nftAuction.createAuction(
            1000 * 100, //持续时间   
            ethers.parseEther('0.01'), //起拍价
            ethers.ZeroAddress, //NFT合约地址
            1 //NFT ID
        )

        const auction = await nftAuction.auctions(0)
        console.log("拍卖创建成功", auction)

        //升级合约
        await deployments.fixture("upgradeNftAuction")

        //读取合约的actions[0]
        const auction2 = await nftAuction.auctions(0)
        console.log("actions[0]: ", auction2)
        expect(auction2.startTime).to.equal(auction.startTime)
    })
})