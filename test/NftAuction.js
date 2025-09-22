const { ethers } = require("hardhat")

describe("Starting Auction...", async() => {
    it("Should start the auction", async () => { 
        const ContractFactory = await ethers.getContractFactory("NftAuction")
        const contract = await ContractFactory.deploy()
        // await contract.deployed();
        await contract.waitForDeployment();

        await contract.createAuction(1000 * 100, ethers.parseEther("0.000000000000000001"), ethers.ZeroAddress, 1)


        const auction = await contract.auctions(0)

        console.log(auction)
    })
})