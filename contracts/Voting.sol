// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title FHE Secure Voting (Demo)
 * @notice Professional, minimal example of an encrypted voting contract for
 *         an FHE-enabled EVM. Ballots are stored as ciphertext (`bytes`).
 *         In a real FHEVM, tallying/verification would be done on ciphertext
 *         and only a commitment or encrypted result would be revealed.
 *
 *         This contract focuses on:
 *         - clean lifecycle (create -> vote -> finalize),
 *         - do-not-leak semantics (no plaintext choices on-chain),
 *         - auditable events & aggregates (without exposing voters' choices).
 */
contract Voting {
    // ---------------------------------------------------------------------
    //                                TYPES
    // ---------------------------------------------------------------------

    /// @dev Public poll descriptor. Plaintext aggregates are hints for UX/analytics.
    struct Poll {
        address creator;   // who created the poll
        bytes   title;     // plaintext or ciphertext title/description
        uint256 start;     // voting window start (inclusive)
        uint256 end;       // voting window end (exclusive)
        bool    active;    // allowed to vote when true & within window
        bool    finalized; // tally published
        // Aggregates (plaintext hints; not the actual vote counts)
        uint256 ballots;   // number of submitted ballots (tx count)
        uint256 voters;    // number of unique addresses voted
    }

    /// @dev Encrypted ballot; choice is never stored in plaintext.
    struct EncryptedBallot {
        address voter;
        bytes   encryptedChoice; // ciphertext of the choice
        uint256 timestamp;       // submission time
    }

    // ---------------------------------------------------------------------
    //                               STORAGE
    // ---------------------------------------------------------------------

    address public owner;

    mapping(uint256 => Poll) public polls;
    uint256 public nextPollId;

    // pollId => ballots
    mapping(uint256 => EncryptedBallot[]) private _ballots;

    // pollId => voter => true if already voted
    mapping(uint256 => mapping(address => bool)) public hasVoted;

    // ---------------------------------------------------------------------
    //                                EVENTS
    // ---------------------------------------------------------------------

    event PollCreated(
        uint256 indexed pollId,
        address indexed creator,
        bytes title,
        uint256 start,
        uint256 end
    );

    event PollStatusChanged(uint256 indexed pollId, bool active);

    event VoteSubmittedEncrypted(
        uint256 indexed pollId,
        address indexed voter,
        bytes encryptedChoice
    );

    /// @notice `encryptedTally` can be an encrypted result or a commitment (e.g., Merkle root).
    event PollFinalized(uint256 indexed pollId, bytes encryptedTally);

    // ---------------------------------------------------------------------
    //                               MODIFIERS
    // ---------------------------------------------------------------------

    modifier onlyOwner() {
        require(msg.sender == owner, "NOT_OWNER");
        _;
    }

    modifier onlyCreator(uint256 pollId) {
        require(msg.sender == polls[pollId].creator, "NOT_CREATOR");
        _;
    }

    modifier pollOpen(uint256 pollId) {
        Poll storage p = polls[pollId];
        require(p.active, "POLL_INACTIVE");
        require(block.timestamp >= p.start && block.timestamp < p.end, "OUT_OF_WINDOW");
        _;
    }

    // ---------------------------------------------------------------------
    //                             INITIALIZATION
    // ---------------------------------------------------------------------

    constructor() {
        owner = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "ZERO_ADDRESS");
        owner = newOwner;
    }

    // ---------------------------------------------------------------------
    //                            POLL LIFECYCLE
    // ---------------------------------------------------------------------

    /// @notice Create a new poll.
    /// @param title  Poll title/description (plaintext or ciphertext).
    /// @param start  Start timestamp (inclusive).
    /// @param end    End timestamp (exclusive). Must be > start and > now.
    function createPoll(bytes calldata title, uint256 start, uint256 end)
        external
        returns (uint256 pollId)
    {
        require(end > start && end > block.timestamp, "INVALID_WINDOW");

        pollId = nextPollId++;
        polls[pollId] = Poll({
            creator: msg.sender,
            title:   title,
            start:   start,
            end:     end,
            active:  true,
            finalized: false,
            ballots: 0,
            voters:  0
        });

        emit PollCreated(pollId, msg.sender, title, start, end);
    }

    /// @notice Pause/resume a poll (creator only).
    function setPollActive(uint256 pollId, bool active_) external onlyCreator(pollId) {
        polls[pollId].active = active_;
        emit PollStatusChanged(pollId, active_);
    }

    // ---------------------------------------------------------------------
    //                                 VOTING
    // ---------------------------------------------------------------------

    /// @notice Submit an encrypted ballot for a poll.
    /// @param pollId      Target poll id.
    /// @param encChoice   Ciphertext of the vote choice.
    function voteEncrypted(uint256 pollId, bytes calldata encChoice)
        external
        pollOpen(pollId)
    {
        require(!hasVoted[pollId][msg.sender], "ALREADY_VOTED");
        hasVoted[pollId][msg.sender] = true;

        _ballots[pollId].push(EncryptedBallot({
            voter: msg.sender,
            encryptedChoice: encChoice,
            timestamp: block.timestamp
        }));

        Poll storage p = polls[pollId];
        p.ballots += 1;
        p.voters  += 1;

        emit VoteSubmittedEncrypted(pollId, msg.sender, encChoice);
    }

    /// @notice Publish an encrypted tally/commitment after the poll ends.
    /// @dev Real FHEVM flow: compute tally on ciphertext, store commitment here.
    function finalizePoll(uint256 pollId, bytes calldata encryptedTally)
        external
        onlyCreator(pollId)
    {
        Poll storage p = polls[pollId];
        require(!p.finalized, "ALREADY_FINALIZED");
        require(block.timestamp >= p.end, "NOT_ENDED");

        p.finalized = true;
        p.active = false;

        emit PollFinalized(pollId, encryptedTally);
    }

    // ---------------------------------------------------------------------
    //                                  VIEWS
    // ---------------------------------------------------------------------

    /// @return Whether the poll is currently accepting votes.
    function isActive(uint256 pollId) external view returns (bool) {
        Poll storage p = polls[pollId];
        return p.active && block.timestamp >= p.start && block.timestamp < p.end;
    }

    /// @return Number of encrypted ballots stored for a poll.
    function getBallotCount(uint256 pollId) external view returns (uint256) {
        return _ballots[pollId].length;
    }

    /// @return creator,title,start,end,active,finalized,ballots,voters
    function getPoll(uint256 pollId)
        external
        view
        returns (
            address creator,
            bytes memory title,
            uint256 start,
            uint256 end,
            bool active,
            bool finalized,
            uint256 ballots,
            uint256 voters
        )
    {
        Poll storage p = polls[pollId];
        return (p.creator, p.title, p.start, p.end, p.active, p.finalized, p.ballots, p.voters);
    }
}
