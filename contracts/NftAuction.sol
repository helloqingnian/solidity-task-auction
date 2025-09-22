// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
// import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";


import "hardhat/console.sol";

import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";


contract NftAuction is Initializable{   //, UUPSUpgradeable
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
        // 参与竞价的资产类型 0x 地址表示eth，其他地址表示erc20
        // 0x0000000000000000000000000000000000000000 表示eth
        address tokenAddress;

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

// AggregatorV3Interface internal priceETHFeed;
    mapping(address => AggregatorV3Interface) public priceFeeds;

    function setPriceFeed(address tokenAddress, address _priceFeed) public {
        // priceETHFeed = AggregatorV3Interface(_priceFeed);
        priceFeeds[tokenAddress] = AggregatorV3Interface(_priceFeed);
    }

    // ETH -> USD => 1766 7512 1800 => 1766.75121800
    // USDC -> USD => 9999 4000 => 0.99994000
    function getChainlinkDataFeedLatestAnswer(address tokenAddress) public view returns (int) {
        AggregatorV3Interface priceFeed = priceFeeds[tokenAddress];
        // prettier-ignore
        (
            /* uint80 roundId */,
            int256 answer,
            /*uint256 startedAt*/,
            /*uint256 updatedAt*/,
            /*uint80 answeredInRound*/
        ) = priceFeed.latestRoundData();
        return answer;
    }


    //创建拍卖
    function createAuction(uint256 _duration, uint256 _startPrice, address _nftAddress, uint256 _nftId) public { //
        // 只有管理者可以创建拍卖
        require(msg.sender == admin, "Only admin can create auction");

        console.log("_duration::======= ",_duration);
        //检查参数
        require(_duration > 6, "Duration must be greater than 10 seconds");
        require(_startPrice > 0, "Start price must be greater than 0");

        IERC721(_nftAddress).approve(address(this), _nftId); //授权NFT合约
        // IERC721(_nftAddress).safeTransferFrom(msg.sender, address(this), _nftId);    // FNT物品的转移给谁

        //创建拍卖
        auctions[nextAuctionId] = Auction({
            seller: msg.sender,
            duration: _duration,
            startPrice: _startPrice,
            highestBidder: address(0),
            highestBid: 0,
            ended: false,
            startTime: block.timestamp,
            nftContract: _nftAddress,
            nftId: _nftId,
            tokenAddress: address(0)
            
        });

        nextAuctionId++;

    }

    //买家参与买单
    function placeBid(uint256 _auctionID, uint256 amount, address _tokenAddress) external payable {

        //可以使用多种虚拟币，判断多少以美金为单位进行转换
        // 统一的价值尺度

        // ETH 是 ？ 美金
        // 1个 USDC 是 ？ 美金
        Auction storage auction = auctions[_auctionID];
        require(!auction.ended && auction.startTime + auction.duration > block.timestamp, "Auction has ended");
        
        uint payValue;
        if(_tokenAddress != address(0)){
            // 处理 ERC20
            payValue = amount * uint(getChainlinkDataFeedLatestAnswer(_tokenAddress));
        }else{
            //处理 ETTH
            amount = msg.value;
            //获取 ETH 对 USD 的价格， address(0)是 setPriceFeed中设置的ETH/USD 的key值
            payValue = amount * uint(getChainlinkDataFeedLatestAnswer(address(0)));
        }

        // require(msg.value > auction.highestBid, "Bid must be higher than highest bid");
        uint startPriceValue = auction.startPrice * uint(getChainlinkDataFeedLatestAnswer(auction.tokenAddress));
        uint highestBidValue = auction.highestBid * uint(getChainlinkDataFeedLatestAnswer(auction.tokenAddress));
        console.log("payValue: , startPriceValue, highestBidValue",payValue, startPriceValue, highestBidValue);
        require(payValue >= startPriceValue && payValue > highestBidValue, "Bid must be higher than start price");
        
        
        // 转移 ERC20代币如 usdc，需要转钱， eth在出价时已经转账在msg对象中
        if (_tokenAddress != address(0)) {
            IERC20(_tokenAddress).transferFrom(msg.sender, address(this), amount);
        }

        //退回之前的最高出价者
        // if(auction.highestBidder != address(0)) {
        //     payable(auction.highestBidder).transfer(auction.highestBid);
        // }
        if(auction.highestBidder != address(0)){
            // address(0)是 setPriceFeed中设置的ETH/USD 的key值
            if(auction.tokenAddress == address(0)) {    // 判断是否为ETH auction.tokenAddress == address(0)
                payable(auction.highestBidder).transfer(auction.highestBid);
            }else{
                // 退回之前的ERC20
                IERC20(auction.tokenAddress).transfer(auction.highestBidder, auction.highestBid);
            }
        }

        auction.tokenAddress = _tokenAddress;
        auction.highestBidder = msg.sender;
        auction.highestBid = amount;
    }


    //结束拍卖
    function endAuction(uint256 _auctionID) external {
        Auction storage auction = auctions[_auctionID];

         console.log("endAuction",auction.startTime,auction.duration,block.timestamp);
         
         //判断当前拍卖是否结束
         require(!auction.ended && (auction.startTime + auction.duration) <= block.timestamp, "Auction has not ended");

         //转移NFT到最高出价者
         IERC721(auction.nftContract).safeTransferFrom(admin, auction.highestBidder, auction.nftId);

         //转移神域的资金到卖家
         //payable(address(this)).transfer(address(this).balance)
         auction.ended = true;

    }


    // function _authorizeUpgrade(address) internal view override {
    //     // 只有管理员可以升级合约
    //     require(msg.sender == admin, "Only admin can upgrade");
    // }

}