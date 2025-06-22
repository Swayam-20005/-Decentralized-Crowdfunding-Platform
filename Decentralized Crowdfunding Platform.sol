// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title Decentralized Crowdfunding Platform
 * @dev A smart contract for creating and managing crowdfunding campaigns
 */
contract Project {
    
    // Struct to represent a crowdfunding campaign
    struct Campaign {
        address payable creator;
        string title;
        string description;
        uint256 targetAmount;
        uint256 currentAmount;
        uint256 deadline;
        bool isActive;
        bool fundsWithdrawn;
    }
    
    // State variables
    mapping(uint256 => Campaign) public campaigns;
    mapping(uint256 => mapping(address => uint256)) public contributions;
    mapping(uint256 => address[]) public contributors;
    
    uint256 public campaignCount;
    uint256 public platformFeePercentage = 2; // 2% platform fee
    address public platformOwner;
      
    // Events
    event CampaignCreated(
        uint256 indexed campaignId,
        address indexed creator,
        string title,
        uint256 targetAmount,
        uint256 deadline
    );
    
    event ContributionMade(
        uint256 indexed campaignId,
        address indexed contributor,
        uint256 amount
    );
    
    event FundsWithdrawn(
        uint256 indexed campaignId,
        address indexed creator,
        uint256 amount
    );
    
    event RefundIssued(
        uint256 indexed campaignId,
        address indexed contributor,
        uint256 amount
    );
    
    // Modifiers
    modifier onlyPlatformOwner() {
        require(msg.sender == platformOwner, "Only platform owner can call this function");
        _;
    }
    
    modifier campaignExists(uint256 _campaignId) {
        require(_campaignId < campaignCount, "Campaign does not exist");
        _;
    }
    
    modifier campaignActive(uint256 _campaignId) {
        require(campaigns[_campaignId].isActive, "Campaign is not active");
        require(block.timestamp <= campaigns[_campaignId].deadline, "Campaign deadline has passed");
        _;
    }
    
    constructor() {
        platformOwner = msg.sender;
    }
    
    /**
     * @dev Core Function 1: Create a new crowdfunding campaign
     * @param _title Campaign title
     * @param _description Campaign description
     * @param _targetAmount Target funding amount in wei
     * @param _durationInDays Campaign duration in days
     */
    function createCampaign(
        string memory _title,
        string memory _description,
        uint256 _targetAmount,
        uint256 _durationInDays
    ) external {
        require(_targetAmount > 0, "Target amount must be greater than 0");
        require(_durationInDays > 0, "Duration must be greater than 0");
        require(bytes(_title).length > 0, "Title cannot be empty");
        require(bytes(_description).length > 0, "Description cannot be empty");
        
        uint256 deadline = block.timestamp + (_durationInDays * 1 days);
        
        campaigns[campaignCount] = Campaign({
            creator: payable(msg.sender),
            title: _title,
            description: _description,
            targetAmount: _targetAmount,
            currentAmount: 0,
            deadline: deadline,
            isActive: true,
            fundsWithdrawn: false
        });
        
        emit CampaignCreated(
            campaignCount,
            msg.sender,
            _title,
            _targetAmount,
            deadline
        );
        
        campaignCount++;
    }
    
    /**
     * @dev Core Function 2: Contribute to a campaign
     * @param _campaignId ID of the campaign to contribute to
     */
    function contributeToCampaign(uint256 _campaignId) 
        external 
        payable 
        campaignExists(_campaignId) 
        campaignActive(_campaignId) 
    {
        require(msg.value > 0, "Contribution must be greater than 0");
        
        Campaign storage campaign = campaigns[_campaignId];
        
        // Record contribution
        if (contributions[_campaignId][msg.sender] == 0) {
            contributors[_campaignId].push(msg.sender);
        }
        
        contributions[_campaignId][msg.sender] += msg.value;
        campaign.currentAmount += msg.value;
        
        emit ContributionMade(_campaignId, msg.sender, msg.value);
    }
    
    /**
     * @dev Core Function 3: Withdraw funds from successful campaign or get refund
     * @param _campaignId ID of the campaign
     */
    function withdrawOrRefund(uint256 _campaignId) 
        external 
        campaignExists(_campaignId) 
    {
        Campaign storage campaign = campaigns[_campaignId];
        
        // Check if campaign deadline has passed
        require(block.timestamp > campaign.deadline, "Campaign is still active");
        
        if (campaign.currentAmount >= campaign.targetAmount) {
            // Campaign successful - allow creator to withdraw
            require(msg.sender == campaign.creator, "Only campaign creator can withdraw funds");
            require(!campaign.fundsWithdrawn, "Funds already withdrawn");
            
            uint256 platformFee = (campaign.currentAmount * platformFeePercentage) / 100;
            uint256 creatorAmount = campaign.currentAmount - platformFee;
            
            campaign.fundsWithdrawn = true;
            campaign.isActive = false;
            
            // Transfer platform fee
            payable(platformOwner).transfer(platformFee);
            
            // Transfer remaining amount to creator
            campaign.creator.transfer(creatorAmount);
            
            emit FundsWithdrawn(_campaignId, msg.sender, creatorAmount);
            
        } else {
            // Campaign failed - allow contributors to get refund
            uint256 contributedAmount = contributions[_campaignId][msg.sender];
            require(contributedAmount > 0, "No contribution found for this address");
            
            contributions[_campaignId][msg.sender] = 0;
            campaign.isActive = false;
            
            payable(msg.sender).transfer(contributedAmount);
            
            emit RefundIssued(_campaignId, msg.sender, contributedAmount);
        }
    }
    
    // View functions
    function getCampaignDetails(uint256 _campaignId) 
        external 
        view 
        campaignExists(_campaignId) 
        returns (
            address creator,
            string memory title,
            string memory description,
            uint256 targetAmount,
            uint256 currentAmount,
            uint256 deadline,
            bool isActive,
            bool fundsWithdrawn
        ) 
    {
        Campaign storage campaign = campaigns[_campaignId];
        return (
            campaign.creator,
            campaign.title,
            campaign.description,
            campaign.targetAmount,
            campaign.currentAmount,
            campaign.deadline,
            campaign.isActive,
            campaign.fundsWithdrawn
        );
    }
    
    function getContributorCount(uint256 _campaignId) 
        external 
        view 
        campaignExists(_campaignId) 
        returns (uint256) 
    {
        return contributors[_campaignId].length;
    }
    
    function getContribution(uint256 _campaignId, address _contributor) 
        external 
        view 
        campaignExists(_campaignId) 
        returns (uint256) 
    {
        return contributions[_campaignId][_contributor];
    }
    
    // Platform management functions
    function updatePlatformFee(uint256 _newFeePercentage) 
        external 
        onlyPlatformOwner 
    {
        require(_newFeePercentage <= 10, "Platform fee cannot exceed 10%");
        platformFeePercentage = _newFeePercentage;
    }
    
    function transferPlatformOwnership(address _newOwner) 
        external 
        onlyPlatformOwner 
    {
        require(_newOwner != address(0), "New owner cannot be zero address");
        platformOwner = _newOwner;
    }
}
