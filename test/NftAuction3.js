const { ethers } = require("hardhat")
const { expect } = require("chai")

describe("Test auction..", async() => {
    it("Should be ok", async () => { 
        await test3();
    })
})

async function test3() {
    const [signer, buyer1,buyer2] = await ethers.getSigners(); // 合约地址20个的两个
    await deployments.fixture(["deployNftAuction"]);

    const nftAuctionProxy = await deployments.get("NftAuctionProxy");
    const nftAuction = await ethers.getContractAt("NftAuction", nftAuctionProxy.address);

    //部署ERC20合约
    const TestERC20 = await ethers.getContractFactory("TestERC20");
    const testERC20 = await TestERC20.deploy();
    await testERC20.waitForDeployment();
    const UsdcAddress = await testERC20.getAddress();

    //真实的预言机在线上，不需要部署。但测试时要使用真实钱包测试，不方便
    //现在部署预言机，自定义汇率，如 1 eth = 2 usd ,  1 usds = 1 usd
    const aggreagatorV3 = await ethers.getContractFactory("AggreagatorV3")
    const priceFeedEthDeploy = await aggreagatorV3.deploy(ethers.parseEther("2"))
    const priceFeedEth = await priceFeedEthDeploy.waitForDeployment()
    const priceFeedEthAddress = await priceFeedEth.getAddress()
    console.log("ethFeed: ", priceFeedEthAddress)
    const priceFeedUSDCDeploy = await aggreagatorV3.deploy(ethers.parseEther("1"))
    const priceFeedUSDC = await priceFeedUSDCDeploy.waitForDeployment()
    const priceFeedUSDCAddress = await priceFeedUSDC.getAddress()
    console.log("usdcFeed: ",  priceFeedUSDCAddress)

    //把汇率设置进汇率中，汇率Map(0,priceFeedETHAddress) Map(UsdcAddress,priceFeedUSDAddress)
    const token2Usd = [{
        token: ethers.ZeroAddress,  // 
        priceFeed: priceFeedEthAddress
    }, {
        token: UsdcAddress,
        priceFeed: priceFeedUSDCAddress
    }]

    for (let i = 0; i < token2Usd.length; i++) {
        const { token, priceFeed } = token2Usd[i];
        await nftAuction.setPriceFeed(token, priceFeed);
    }

    // 1 部署ERC721合约
    const TestERC721 = await ethers.getContractFactory("TestERC721");
    const testERC721 = await TestERC721.deploy();
    await testERC721.waitForDeployment();
    const testERC721Address = await testERC721.getAddress();

    

    console.log("testERC721Address::  ", testERC721Address)
    console.log("nftAuctionProxy.address: ", nftAuctionProxy.address);

    // mint 10个 NFT, 初始化有10个拍品要拍，只测试第一个
    for (let i = 0; i < 10; i++){
        await testERC721.mint(signer.address, i + 1);
    }

    const tokenId = 1;

    //给代理合约授权
    await testERC721.connect(signer).setApprovalForAll(nftAuctionProxy.address, true);

    await nftAuction.createAuction(10, ethers.parseEther("0.01"), testERC721Address, tokenId);

    const auction = await nftAuction.auctions(0);

    console.log("创建拍卖成功：：", auction);

    
    let tx;
    // 3. 购买者参与拍卖
    // await nftAuction.connect(buyer2).placeBid(0, {value: ethers.parseEther("9.8")});
     // ETH参与竞价，出价 0.01ETH
    tx = await nftAuction.connect(buyer1).placeBid(0, 0, ethers.ZeroAddress, { value: ethers.parseEther("0.01") });
    await tx.wait()

    console.log("UsdcAddress: ", UsdcAddress)

    // USDC参与竞价 出价 101 usdc，
    // 向 buyer2 转移 USDC 代币,初始化buy2账户有1000 usdc 
    tx = await testERC20.connect(signer).transfer(buyer2, ethers.parseEther("1000"))
    await tx.wait()

    // 授权并出价
    tx = await testERC20.connect(buyer2).approve(nftAuctionProxy.address, ethers.MaxUint256)
    await tx.wait()
    tx = await nftAuction.connect(buyer2).placeBid(0, ethers.parseEther("101"), UsdcAddress);
    await tx.wait()
    


    // 4 结束拍卖
    // 等待 10s 
    await new Promise(resolve => setTimeout(resolve, 1000 * 10));

    await nftAuction.connect(signer).endAuction(0);

    // 验证结果
    const auctionResult = await nftAuction.auctions(0);
    console.log("结束拍卖后读取拍卖成功：：", auctionResult.highestBidder);
    expect(auctionResult.highestBidder).to.equal(buyer2.address);
    expect(auctionResult.highestBid).to.equal(ethers.parseEther("101"));



    // 验证购买者是否获得NFT
    const owner = await testERC721.ownerOf(tokenId);
    console.log("owner:: ", owner);
    expect(owner).to.equal(buyer2.address);
}