// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";


contract NftAuctionV2 is Initializable {
    struct Auction {
        address seller; //卖家地址
        uint256 duration;   //拍卖持续时间
        uint256 startPrice; //起拍价
        uint256 startTime;  //开始时间
        bool ended; //是否结束

        address highestBidder; //最高出价者
        uint256 highestBid; //最高出价

        address nftContract; //NFT合约地址
        uint256 nftId; //NFT ID
    }

    mapping(uint256 => Auction) public auctions; //拍卖列表

    address public admin; //管理员地址

    uint256 public nextAuctionId; //下一个拍卖ID
    
    // constructor() {
    //     admin = msg.sender; //设置管理员
    // }

    //合约升级
    function initialize() public initializer {
        admin = msg.sender;
    }

    //创建拍卖
    function createAuction(uint256 _duration, uint256 _startPrice, address _nftAddress, uint256 _nftId) public { //
        // 只有管理者可以创建拍卖
        require(msg.sender == admin, "Only admin can create auction");

        //检查参数
        require(_duration > 1000 * 60, "Duration must be greater than 1000 seconds");
        require(_startPrice > 0, "Start price must be greater than 0");
        auctions[nextAuctionId] = Auction({
            seller: msg.sender,
            duration: _duration,
            startPrice: _startPrice,
            highestBidder: address(0),
            highestBid: 0,
            ended: false,
            startTime: block.timestamp,
            nftContract: _nftAddress,
            nftId: _nftId
        });

        nextAuctionId++;
    }

    //买家参与买单
    function placeBid(uint256 _auctionID) external payable {
        Auction storage auction = auctions[_auctionID];
        require(!auction.ended && auction.startTime + auction.duration > block.timestamp, "Auction has ended");
        require(msg.value > auction.highestBid, "Bid must be higher than highest bid");
        //退回之前的最高出价者
        if(auction.highestBidder != address(0)) {
            payable(auction.highestBidder).transfer(auction.highestBid);
        }
        auction.highestBidder = msg.sender;
        auction.highestBid = msg.value;
    }

    function testHello() public pure returns (string memory) {
        return "hello";
    }

}