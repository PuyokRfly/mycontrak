// SPDX-License-Identifier: MIT
pragma solidity 0.8.20; // FIX: Use fixed pragma version

// ===== INTERFACE =====
interface IERC721 {
    function safeTransferFrom(address from, address to, uint256 tokenId) external;
    function ownerOf(uint256 tokenId) external view returns (address); 
}
interface IERC1155 {
    function safeTransferFrom(address from, address to, uint256 id, uint256 amount, bytes calldata data) external;
    function balanceOf(address account, uint256 id) external view returns (uint256);
}
import "@openzeppelin/contracts-upgradeable/token/ERC20/IERC20Upgradeable.sol";
// Tambahan interface untuk royalty
interface IERC2981 {
    function royaltyInfo(uint256 tokenId, uint256 salePrice) external view returns (address, uint256);
}
interface IERC165Custom {
    function supportsInterface(bytes4 interfaceId) external view returns (bool);
}

// ===== LIBRARY OPENZEPPELIN =====
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/PausableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/token/ERC721/utils/ERC721HolderUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/token/ERC20/utils/SafeERC20Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/token/ERC1155/utils/ERC1155HolderUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";


// Custom errors generated to replace revert strings
error ErrBiayaTidakBolehLebihDari10(); // "PUYOK: Biaya tidak boleh lebih dari 10%"
error ErrPenggunaDiblokir(); // "PUYOK: Pengguna diblokir."
error ErrAsetDiblokir(); // "PUYOK: Aset diblokir."
error ErrHargaHarusLebihDariNol(); // "PUYOK: Harga harus lebih dari nol"
error ErrAlamatAsetTidakBolehSamaDenganAlamatBiaya(); // "PUYOK: Alamat aset tidak boleh sama dengan alamat biaya."
error ErrMetodePembayaranTidakDiizinkan(); // "PUYOK: Metode pembayaran tidak diizinkan."
error ErrBiayaOrderTidakBolehLebihDari10(); // "PUYOK: Biaya order tidak boleh lebih dari 10%"
error ErrKoleksiNftTidakDiizinkan(); // "PUYOK: Koleksi NFT tidak diizinkan."
error ErrForwarderTidakTerdaftarSebagaiRelayer(); // "PUYOK: Forwarder tidak terdaftar sebagai relayer."
error ErrJumlahTokenHarusLebihDariNol(); // "PUYOK: Jumlah token harus lebih dari nol"
error ErrJumlahAsetHarusLebihDariNol(); // "PUYOK: Jumlah aset harus lebih dari nol"
error ErrBiayaGasHarusLebihDariNol(); // "PUYOK: Biaya gas harus lebih dari nol."
error ErrMaksimal50OrderPerHalaman(); // "PUYOK: Maksimal 50 order per halaman"
error ErrOrderIniSudahTidakTersedia(); // "PUYOK: Order ini sudah tidak tersedia."
error ErrAndaTidakBisaMembeliOrderAndaSendiri(); // "PUYOK: Anda tidak bisa membeli order Anda sendiri."
error ErrOrderSudahKadaluarsa(); // "PUYOK: Order sudah kadaluarsa."
error ErrPenjualDiblokir(); // "PUYOK: Penjual diblokir."
error ErrPembeliDiblokir(); // "PUYOK: Pembeli diblokir."
error ErrOrderTidakDalamStatusLocked(); // "PUYOK: Order tidak dalam status 'Locked'."
error ErrOrderYangSudahSelesaiTidakBisaDibatalkan(); // "PUYOK: Order yang sudah selesai tidak bisa dibatalkan."
error ErrHanyaBisaDibatalkanSetelah1Jam(); // "PUYOK: Hanya bisa dibatalkan setelah 1 jam."
error ErrOrderTidakAktifAtauSudahDiproses(); // "PUYOK: Order tidak aktif atau sudah diproses."
error ErrOrderBelumKadaluarsa(); // "PUYOK: Order belum kadaluarsa."
error ErrSengketaHanyaBisaDiajukanUntukOrderLocked(); // "PUYOK: Sengketa hanya bisa diajukan untuk order 'Locked'."
error ErrHanyaPenjualAtauPembeliYangBisaMengajukanSengketa(); // "PUYOK: Hanya penjual atau pembeli yang bisa mengajukan sengketa."
error ErrSengketaSudahDiselesaikan(); // "PUYOK: Sengketa sudah diselesaikan."
error ErrMasaVotingSudahBerakhir(); // "PUYOK: Masa voting sudah berakhir."
error ErrMasaVotingBelumBerakhir(); // "PUYOK: Masa voting belum berakhir."
error ErrJumlahHarusLebihDariNol(); // "PUYOK: Jumlah harus lebih dari nol."
error ErrSaldoTidakCukup(); // "PUYOK: Saldo tidak cukup."
error ErrTokenidHarusLebihDariNol(); // "PUYOK: TokenId harus lebih dari nol."
error ErrIdTokenHarusLebihDariNol(); // "PUYOK: ID token harus lebih dari nol."
error ErrTidakAdaSaldoEthYangBisaDitarik(); // "PUYOK: Tidak ada saldo ETH yang bisa ditarik."
error ErrGagalMentransferEth(); // "PUYOK: Gagal mentransfer ETH."
error ErrRoyaltyEthTransferFailed(); // "Royalty ETH transfer failed"

// New custom errors from the diff
error UnauthorizedAccess(); // Custom error for unauthorized access
error InvalidInput(string reason); // Example of a custom error for invalid input
error LongString(string field); // Custom error for long strings

// Additional custom errors for gas optimization
error ContractPaused();
error ActionNotScheduled();
error TimelockNotExpired();
error ActionAlreadyExecuted();
error InsufficientBalance(uint256 balance, uint256 requested);


    event RoyaltyPayoutFailed(address indexed nft, uint256 tokenId, address indexed receiver, uint256 amount);
    event RoyaltyDue(uint256 indexed orderId, address indexed receiver, uint256 amount);

contract EscrowPUYOK is Initializable, OwnableUpgradeable, PausableUpgradeable, ReentrancyGuardUpgradeable, ERC721HolderUpgradeable, ERC1155HolderUpgradeable, UUPSUpgradeable {
    // Custom errors (gas optimized)
    error ErrAuto1(); // "PUYOK: Alamat aset tidak boleh kosong"
    error ErrAuto2(); // "PUYOK: Metode pembayaran tidak boleh kosong"
    error ErrAuto3(); // "PUYOK: Catatan terlalu panjang"
    error ErrAuto4(); // "PUYOK: Metadata URI terlalu panjang"
    error ErrAuto5(); // "PUYOK: Alamat token tidak boleh kosong."

        // Perbaikan: Ganti variable yang bermasalah dengan yang proper
        address public immutable contractAddress;


    using SafeERC20Upgradeable for IERC20Upgradeable;

    // === STATE VARIABLES ===

    address public feeAddress;
    uint256 public feePercent;

    address public trustedForwarder; // Alamat trusted forwarder untuk meta-transactions
    mapping(address => uint256) private _nonces; // Nonce per user untuk replay protection
    uint256 public totalGasSponsored; // Total gas yang disponsori oleh PUYOK

    uint256 public version; // Versi kontrak (future-proofing upgrade)

    enum PaymentChannel { FiatOffChain, OnChainCrypto }
    enum OrderType { Sell, Buy } // Tipe order: Jual atau Beli

    // [PERBAIKAN KRITIS] Struct Order dengan storage optimization
    struct Order {
        uint128 id;                    // 16 bytes - reduced from uint256
        uint128 price;                 // 16 bytes - reduced from uint256
        address payable seller;        // 20 bytes
        address buyer;                 // 20 bytes
        address assetAddress;          // 20 bytes
        uint256 assetId;               // 32 bytes
        uint256 assetAmount;           // 32 bytes
        AssetType assetType;           // 1 byte
        OrderStatus status;            // 1 byte
        PaymentChannel paymentChannel; // 1 byte
        OrderType orderType;           // 1 byte
        uint256 lockedAt;              // 32 bytes
        uint224 deadline;              // 28 bytes
        uint224 createdAt;             // 28 bytes
        uint256 orderFeePercent;       // 32 bytes
        string paymentMethod;          // 32 bytes (pointer)
        string notes;                  // 32 bytes (pointer)
        string metadataURI;            // 32 bytes (pointer)
    }

    // [BARU] Struct untuk parameter input order (digunakan oleh fungsi createOrderERC...)
    // Ini membantu mengatasi Stack too deep
    struct OrderInput {
        address assetAddress;
        uint256 assetId;
        uint256 assetAmount;
        uint256 priceInIDR;
        uint256 deadline;
        string paymentMethod;
        string notes;
        string metadataURI;
        PaymentChannel paymentChannel;
        uint256 orderFeePercent;
        OrderType orderType;
        bool isSpecialBehavior; // [BARU] Untuk menandai perilaku unik
        AssetType assetType; // [PERBAIKAN KRITIS] Tambahkan assetType ke OrderInput
    }

    enum OrderStatus { Active, Locked, Completed, Cancelled, Disputed, DisputeResolved, Refunded }
    enum AssetType { ERC20, ERC721, ERC1155 }

    uint256 public orderCounter;
    mapping(uint256 => Order) public orders;

    // Optimized storage structure for user data
    struct UserData {
        uint256 successfulTrades;
        bool blacklisted;
        uint256 lastActionTime;
        uint256 actionCount;
    }
    
    mapping(address => UserData) public userData;
    mapping(address => bool) public blacklistedAssets;

    mapping(string => bool) public allowedPaymentMethods;

    mapping(address => bool) public relayers; // Mapping untuk mengelola daftar relayer yang diizinkan

    // [TAMBAHAN] State variables untuk fitur baru
    mapping(uint256 => string) public disputeReason;
    mapping(address => bool) public allowedNFTCollections;

    // === TIMELOCK SYSTEM ===
    struct Timelock {
        uint256 delay;
        mapping(bytes32 => uint256) pendingActions;
        mapping(bytes32 => bool) executedActions;
    }
    Timelock public timelock;
    uint256 private constant TIMELOCK_DELAY = 24 hours; // 24 jam delay untuk admin actions
    
    // === CIRCUIT BREAKER ===
    bool public emergencyStop;
    address public circuitBreaker;
    
    // === RATE LIMITING ===
    uint256 private constant RATE_LIMIT_PERIOD = 1 hours;
    uint256 private constant MAX_ACTIONS_PER_PERIOD = 10;
    
    // === ENHANCED VALIDATION CONSTANTS ===
    uint256 private constant MIN_PRICE = 1000; // Minimum price 1000 IDR
    uint256 private constant MAX_DEADLINE_DAYS = 30; // Maximum deadline 30 days
    
    // === STORAGE OPTIMIZATION CONSTANTS ===
    uint256 private constant NOT_LOCKED = 1; // Avoid zero-to-one storage writes
    uint256 private constant LOCKED = 2;
    uint256 public constant VERSION = 1001; // Contract version
    
    // === ROLE-BASED ACCESS CONTROL ===
    mapping(bytes32 => mapping(address => bool)) public roles;
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

    struct Proposal {
        uint256 id;
        string description;
        uint256 voteYes;
        uint256 voteNo;
        bool executed;
    }
    // mapping(uint256 => Proposal) public proposals;
    // uint256 public proposalCounter;


    // === EVENTS ===
    // Event OrderCreated sekarang memiliki 12 parameter, sesuai dengan struct Order
    event OrderCreated(uint256 orderId, address indexed seller, address indexed assetAddress, AssetType assetType, uint256 price, uint256 deadline, string paymentMethod, string notes, string metadataURI, PaymentChannel paymentChannel, uint256 orderFeePercent, uint256 createdAt, OrderType orderType, bool isSpecialBehavior);
    event OrderLocked(uint256 orderId, address indexed buyer);
    event OrderCompleted(uint256 orderId);
    event OrderCancelled(uint256 orderId, address indexed cancelledBy); // Tambah cancelledBy
    event FeeAddressUpdated(address newAddress);
    event FeePercentUpdated(uint256 newPercent);
    event EmergencyWithdrawal(address indexed tokenAddress, address indexed to, uint256 amount);
    event EmergencyWithdrawalETH(address indexed to, uint256 amount);
    event DisputeRaised(uint256 indexed orderId, address indexed raiser, string reason);
    event DisputeResolved(uint256 indexed orderId, address indexed resolver, string decision, bytes32 evidenceHash);
    event TrustedForwarderSet(address indexed newForwarder);
    event BlacklistUpdated(address indexed assetOrUser, bool isAsset, bool status);
    event AllowedPaymentMethodUpdated(string method, bool status);
    event GasSponsored(address indexed user, uint256 gasCost);
    event RelayerUpdated(address indexed relayer, bool status);
    event AdminAction(address indexed admin, bytes32 indexed action, string actionText, bytes data);
    
    // === TIMELOCK EVENTS ===
    event TimelockActionScheduled(bytes32 indexed actionHash, string action, uint256 scheduledTime);
    event TimelockActionExecuted(bytes32 indexed actionHash, address indexed executor);
    
    // === CIRCUIT BREAKER EVENTS ===
    event EmergencyStopTriggered(address indexed trigger);
    event NormalOperationResumed(address indexed resumer);
    
    // === ENHANCED EVENT LOGGING ===
    event AdminActionDetailed(
        address indexed admin,
        bytes32 indexed action,
        string actionText,
        bytes data,
        uint256 timestamp,
        uint256 blockNumber
    );
    
    // === ROLE MANAGEMENT EVENTS ===
    event RoleGranted(bytes32 indexed role, address indexed account, address indexed sender);
    event RoleRevoked(bytes32 indexed role, address indexed account, address indexed sender);
    
    // === MISSING EVENTS ===
    event NFTCollectionWhitelisted(address indexed collection, bool status);
    event OrderInputValidated(uint256 indexed orderId, address indexed user);
    event RelayerNonceValidated(address indexed user, uint256 nonce);
    event OrderValidationCompleted(uint256 indexed orderId, bool isValid);


    // ===== CUSTOM ERRORS =====
error InvalidInput(string reason);
error InsufficientBalance(uint256 balance, uint256 requested);
error StringTooLong(string field, uint256 maxLength);
error EmptyArray(string reason);


    // === INITIALIZER (Pengganti Constructor untuk Kontrak Upgradable) ===
    function initialize(address _initialOwner, address _feeAddress, uint256 _feePercent, address _initialTrustedForwarder) public initializer {
        __Ownable_init(_initialOwner); // <-- expects address argument
        __Pausable_init(); // FIX: Ensure Pausable is initialized
        __ReentrancyGuard_init();
        __UUPSUpgradeable_init();
        trustedForwarder = _initialTrustedForwarder; 
        version = VERSION;
        contractAddress = address(this); // Inisialisasi contract address
        
        // Inisialisasi timelock system
        timelock.delay = TIMELOCK_DELAY;
        
        // Inisialisasi circuit breaker
        circuitBreaker = _initialOwner; // Owner juga sebagai circuit breaker
        
        // Inisialisasi role-based access control
        roles[ADMIN_ROLE][_initialOwner] = true;
        roles[OPERATOR_ROLE][_initialOwner] = true;

        // Validasi tambahan untuk Pausable
        require(!paused(), "Contract should start unpaused");

        if (_feeAddress == address(0)) revert InvalidInput("Fee address required");
        if (!(_feePercent <= 1000)) revert InvalidInput("Fee cannot exceed 10%"); // Using custom error
        
        feeAddress = _feeAddress;
        feePercent = _feePercent;
    }

    // Fungsi untuk mendapatkan nonce pengguna (dari _nonces mapping)
    function getNonce(address from) public view returns (uint256) {
        return _nonces[from];
    }

    // [NEW] Function to demonstrate caching array length
    function exampleFunction() public {
        uint256 length = orderCounter; // Cache the length of orders
        for (uint256 i = 1; i <= length;) {
            Order storage order = orders[i];
            // Process each order
            unchecked { ++i; }
        }
    }

    // Fungsi internal untuk mendapatkan nonce dari msg.data (dari relayer)
    function _getNonceFromMsgData() internal pure returns (uint256) {
        bytes calldata data = msg.data;
        return abi.decode(data[data.length - 52 : data.length - 20], (uint256));
    }


    // [BARU] Fungsi publik untuk estimasi biaya release (untuk frontend)
    function estimateReleaseFee(uint256 _orderId) public view returns (uint256) {
        Order storage order = orders[_orderId];
        if (order.assetType == AssetType.ERC20) {
            return (order.assetAmount * order.orderFeePercent) / 10000;
        }
        return 0; // Tidak ada potongan on-chain untuk NFT/ERC1155 saat ini
    }

    // [BARU] Fungsi untuk mengelola whitelist koleksi NFT
    function setAllowedNFTCollection(address _collectionAddress, bool _status) external payable onlyOwner {
        if (_collectionAddress == address(0)) revert InvalidInput("Collection address required");
        allowedNFTCollections[_collectionAddress] = _status;
        emit NFTCollectionWhitelisted(_collectionAddress, _status);
        emit BlacklistUpdated(_collectionAddress, true, !_status); // Re-use event, isAsset=true, status=kebalikan _status
    }


    // [BARU] Fungsi internal untuk memvalidasi input order umum
    function _validateOrderInput(OrderInput calldata input) private view {
        if (!(!userData[msg.sender].blacklisted)) revert ErrPenggunaDiblokir();
        if (!(!blacklistedAssets[input.assetAddress])) revert ErrAsetDiblokir();
        require(input.assetAddress != address(0), "PUYOK: Alamat aset tidak boleh kosong");
        if (!(input.priceInIDR != 0)) revert ErrHargaHarusLebihDariNol();
        if (!(input.assetAddress != feeAddress)) revert ErrAlamatAsetTidakBolehSamaDenganAlamatBiaya();
        if (input.paymentChannel == PaymentChannel.FiatOffChain) {
            if (!(allowedPaymentMethods[input.paymentMethod])) revert ErrMetodePembayaranTidakDiizinkan();
        }
        if (!(input.orderFeePercent <= 1000)) revert ErrBiayaOrderTidakBolehLebihDari10();
        // Validasi whitelist koleksi NFT
        if (input.assetType == AssetType.ERC721 || input.assetType == AssetType.ERC1155) {
            if (!(allowedNFTCollections[input.assetAddress])) revert ErrKoleksiNftTidakDiizinkan();
        }
    }

    // [BARU] Fungsi internal untuk memeriksa relayer dan nonce
    function _checkRelayerAndNonce() private {
        if (msg.sender == trustedForwarder) {
            if (!(relayers[msg.sender])) revert ErrForwarderTidakTerdaftarSebagaiRelayer();
            if (_nonces[abi.decode(msg.data[msg.data.length - 20 :], (address))] != _getNonceFromMsgData()) revert InvalidInput("Invalid nonce");
            _nonces[abi.decode(msg.data[msg.data.length - 20 :], (address))]++;
        }
        // Rate Limit Relayer (off-chain, ini hanya placeholder on-chain)
        // Logika rate limiting per user/per relayer harus diimplementasikan di server relayer off-chain
        // Kontrak tidak bisa membatasi frekuensi panggilan secara efisien.
    }


    // === FUNGSI PEMBUATAN ORDER ===
    /// @notice Creates an order for ERC721 assets with enhanced input validation and reentrancy protection.
    /// @param input Struct containing order parameters.
    function createOrderERC721(OrderInput calldata input) public whenNotPaused whenNotEmergency rateLimited nonReentrant {
        // Enhanced input validation
        if (input.assetAddress == address(0)) revert ErrAuto1();
        if (!(input.priceInIDR != 0)) revert ErrHargaHarusLebihDariNol();
        if (bytes(input.paymentMethod).length == 0) revert ErrAuto2();
        if (bytes(input.notes).length >= 501) revert LongString("notes");
        if (bytes(input.metadataURI).length >= 201) revert LongString("metadataURI");

        _validateOrderInput(input);
        AssetType forcedType = AssetType.ERC721; // enforce type

        IERC721(input.assetAddress).safeTransferFrom(msg.sender, contractAddress, input.assetId);

        uint256 finalDeadline = input.deadline == 0 ? block.timestamp + 1 hours : input.deadline;

        // Create the order
        _createOrder(
            payable(msg.sender),
            input.assetAddress,
            input.assetId,
            1,
            input.priceInIDR,
            forcedType,
            finalDeadline,
            input.paymentMethod,
            input.notes,
            input.metadataURI,
            input.paymentChannel,
            input.orderFeePercent,
            input.orderType,
            input.isSpecialBehavior
        );
    }

    /// @notice Creates an order for ERC20 assets with enhanced input validation.
    /// @param input Struct containing order parameters.
    function createOrderERC20(OrderInput calldata input) public whenNotPaused whenNotEmergency nonReentrant {
        if (input.assetAddress == address(0)) revert ErrAuto1();
        if (!(input.priceInIDR != 0)) revert ErrHargaHarusLebihDariNol();
        if (!(input.assetAmount != 0)) revert ErrJumlahTokenHarusLebihDariNol();
        if (bytes(input.paymentMethod).length == 0) revert ErrAuto2();
        if (bytes(input.notes).length >= 501) revert LongString("notes");
        if (bytes(input.metadataURI).length >= 201) revert LongString("metadataURI");

        _validateOrderInput(input);
        AssetType forcedType = AssetType.ERC20; // enforce type
        IERC20Upgradeable(input.assetAddress).safeTransferFrom(msg.sender, contractAddress, input.assetAmount);

        uint256 finalDeadline = input.deadline == 0 ? block.timestamp + 1 hours : input.deadline;

        _createOrder(
            payable(msg.sender),
            input.assetAddress,
            0,
            input.assetAmount,
            input.priceInIDR,
            forcedType,
            finalDeadline,
            input.paymentMethod,
            input.notes,
            input.metadataURI,
            input.paymentChannel,
            input.orderFeePercent,
            input.orderType,
            input.isSpecialBehavior
        );
    }

    /// @notice Creates an order for ERC1155 assets with enhanced input validation.
    /// @param input Struct containing order parameters.
    function createOrderERC1155(OrderInput calldata input) public whenNotPaused whenNotEmergency nonReentrant {
        if (input.assetAddress == address(0)) revert ErrAuto1();
        if (!(input.priceInIDR != 0)) revert ErrHargaHarusLebihDariNol();
        if (!(input.assetAmount != 0)) revert ErrJumlahAsetHarusLebihDariNol();
        if (bytes(input.paymentMethod).length == 0) revert ErrAuto2();
        if (bytes(input.notes).length >= 501) revert LongString("notes");
        if (bytes(input.metadataURI).length >= 201) revert LongString("metadataURI");

        _validateOrderInput(input);
        AssetType forcedType = AssetType.ERC1155; // enforce type

        IERC1155(input.assetAddress).safeTransferFrom(msg.sender, contractAddress, input.assetId, input.assetAmount, "");

        uint256 finalDeadline = input.deadline == 0 ? block.timestamp + 1 hours : input.deadline;

        _createOrder(
            payable(msg.sender),
            input.assetAddress,
            input.assetId,
            input.assetAmount,
            input.priceInIDR,
            forcedType,
            finalDeadline,
            input.paymentMethod,
            input.notes,
            input.metadataURI,
            input.paymentChannel,
            input.orderFeePercent,
            input.orderType,
            input.isSpecialBehavior
        );
    }

    /// @dev Internal function to create an order. Used by createOrderERC721/20/1155.
    function _createOrder(
        address payable _seller,
        address _assetAddress,
        uint256 _assetId,
        uint256 _assetAmount,
        uint256 _price,
        AssetType _assetType,
        uint256 _deadline,
        string memory _paymentMethod,
        string memory _notes,
        string memory _metadataURI,
        PaymentChannel _paymentChannel,
        uint256 _orderFeePercent,
        OrderType _orderType,
        bool _isSpecialBehavior
    ) internal {
        orderCounter++;
        Order storage newOrder = orders[orderCounter];
        newOrder.id = uint128(orderCounter);
        newOrder.price = uint128(_price);
        newOrder.seller = _seller;
        newOrder.buyer = address(0);
        newOrder.assetAddress = _assetAddress;
        newOrder.assetId = _assetId;
        newOrder.assetAmount = _assetAmount;
        newOrder.assetType = _assetType;
        newOrder.status = OrderStatus.Active;
        newOrder.paymentChannel = _paymentChannel;
        newOrder.orderType = _orderType;
        newOrder.lockedAt = NOT_LOCKED;
        newOrder.deadline = uint224(_deadline);
        newOrder.createdAt = uint224(block.timestamp);
        newOrder.orderFeePercent = _orderFeePercent;
        newOrder.paymentMethod = _paymentMethod;
        newOrder.notes = _notes;
        newOrder.metadataURI = _metadataURI;
        emit OrderCreated(orderCounter, _seller, _assetAddress, _assetType, _price, _deadline, _paymentMethod, _notes, _metadataURI, _paymentChannel, _orderFeePercent, uint224(block.timestamp), _orderType, _isSpecialBehavior);
    }

    /// @notice Batch create ERC721 orders.
    /// @param inputs Array of OrderInput structs for ERC721.
    function batchCreateOrderERC721(OrderInput[] calldata inputs) external whenNotPaused {
        uint256 __len_i = inputs.length;
        for (uint256 i; i < __len_i;) {
            createOrderERC721(inputs[i]);
            unchecked { ++i; }
        }
    }

    /// @notice Batch create ERC20 orders.
    /// @param inputs Array of OrderInput structs for ERC20.
    function batchCreateOrderERC20(OrderInput[] calldata inputs) external whenNotPaused {
        uint256 __len_i = inputs.length;
        for (uint256 i; i < __len_i;) {
            createOrderERC20(inputs[i]);
            unchecked { ++i; }
        }
    }

    /// @notice Batch create ERC1155 orders.
    /// @param inputs Array of OrderInput structs for ERC1155.
    function batchCreateOrderERC1155(OrderInput[] calldata inputs) external whenNotPaused {
        uint256 __len_i = inputs.length;
        for (uint256 i; i < __len_i;) {
            createOrderERC1155(inputs[i]);
            unchecked { ++i; }
        }
    }

    /// @notice Batch lock orders for payment.
    /// @param orderIds Array of order IDs to lock.
    function batchLockOrderForPayment(uint256[] calldata orderIds) external whenNotPaused {
        uint256 __len_i = orderIds.length;
        for (uint256 i; i < __len_i;) {
            lockOrderForPayment(orderIds[i]);
            unchecked { ++i; }
        }
    }

    /// @notice Enhanced gas sponsorship logic (add comments for extensibility).
    /// @param user Address of the user sponsored.
    /// @param gasCost Amount of gas sponsored.
    function reportGasSponsored(address user, uint256 gasCost) external payable onlyOwner {
        if (user == address(0)) revert InvalidInput("User address required");
        if (!(gasCost != 0)) revert ErrBiayaGasHarusLebihDariNol();
        // Future extensibility: add dynamic sponsorship rules here.
        totalGasSponsored = totalGasSponsored + gasCost;
        emit GasSponsored(user, gasCost);
    }

    /// @notice Get active orders with pagination (gas optimized).
    /// @param offset Start index.
    /// @param limit Maximum number of results (max 50).
    /// @return activeOrders Array of active orders.
    function getActiveOrders(uint256 offset, uint256 limit) external view returns (Order[] memory activeOrders) {
        if (!(limit <= 50)) revert ErrMaksimal50OrderPerHalaman();
        uint256 activeCount;
        uint256 totalCount;
        // Use memory variables for gas optimization
        uint256 counter = orderCounter;
        for (uint256 i = 1; i <= counter && totalCount < offset + limit;) {
            Order storage order = orders[i];
            OrderStatus status = order.status;
            uint224 deadline = order.deadline;
            if (status == OrderStatus.Active && block.timestamp <= deadline) {
                if (totalCount >= offset) {
                    activeCount++;
                }
                totalCount++;
            }
            unchecked { ++i; }
        }
        activeOrders = new Order[](activeCount);
        uint256 currentIndex;
        totalCount;
        for (uint256 i = 1; i <= counter && currentIndex < activeCount;) {
            Order storage order = orders[i];
            OrderStatus status = order.status;
            uint224 deadline = order.deadline;
            if (status == OrderStatus.Active && block.timestamp <= deadline) {
                if (totalCount >= offset) {
                    activeOrders[currentIndex] = order;
                    unchecked { ++currentIndex; }
                }
                unchecked { ++totalCount; }
            }
            unchecked { ++i; }
        }
    }

    // === FUNGSI SIKLUS HIDUP ORDER ===

    function lockOrderForPayment(uint256 _orderId) public whenNotPaused {
        if (!(!userData[msg.sender].blacklisted)) revert ErrPenggunaDiblokir();

        if (msg.sender == trustedForwarder) {
            if (!(relayers[msg.sender])) revert ErrForwarderTidakTerdaftarSebagaiRelayer();
            require(_nonces[abi.decode(msg.data[msg.data.length - 20 :], (address))] == _getNonceFromMsgData(), "PUYOK: Nonce tidak valid atau sudah digunakan.");
            _nonces[abi.decode(msg.data[msg.data.length - 20 :], (address))]++;
        }

        Order storage order = orders[_orderId];
        if (!(order.status == OrderStatus.Active)) revert ErrOrderIniSudahTidakTersedia();
        if (!(msg.sender != order.seller)) revert ErrAndaTidakBisaMembeliOrderAndaSendiri();
        if (!(block.timestamp <= order.deadline)) revert ErrOrderSudahKadaluarsa();

        order.buyer = msg.sender;
        order.status = OrderStatus.Locked;
        order.lockedAt = block.timestamp;

        emit OrderLocked(_orderId, msg.sender);
    }

    /// @notice Release asset to buyer with royalty support for ERC721/ERC1155
    function releaseAssetToBuyer(uint256 _orderId) external payable onlyOwner nonReentrant {
        Order storage order = orders[_orderId];
        _validateRelease(order);

        // Royalty support for ERC721/ERC1155, only for OnChainCrypto
        if (order.paymentChannel == PaymentChannel.OnChainCrypto &&
            (order.assetType == AssetType.ERC721 || order.assetType == AssetType.ERC1155)) {
            bool supports2981 = false;
            try IERC165Custom(order.assetAddress).supportsInterface(type(IERC2981).interfaceId) returns (bool result) {
                supports2981 = result;
            } catch {
                delete supports2981;
            }
            if (supports2981) {
                (address royaltyReceiver, uint256 royaltyAmount) = IERC2981(order.assetAddress).royaltyInfo(order.assetId, order.price);
                if (royaltyReceiver != address(0) && royaltyAmount != 0) {
                    emit AdminAction(
                        msg.sender,
                        actionId("RoyaltyDue"),
                        "RoyaltyDue",
                        bytes.concat(
                            abi.encodePacked(_orderId),
                            abi.encodePacked(royaltyReceiver),
                            abi.encodePacked(royaltyAmount)
                        )
                    );
                }
            }
        }

        _processRelease(order);
        _updateTradeStats(order);
        emit OrderCompleted(_orderId);
    }

    function _validateRelease(Order storage order) private view {
        if (!(!blacklistedUsers[order.seller])) revert ErrPenjualDiblokir();
        if (!(!blacklistedUsers[order.buyer])) revert ErrPembeliDiblokir();
        if (!(order.status == OrderStatus.Locked)) revert ErrOrderTidakDalamStatusLocked();
        require(order.buyer != address(0), "PUYOK: Belum ada pembeli.");
        if (!(block.timestamp <= order.deadline)) revert ErrOrderSudahKadaluarsa();
    }

    function _processRelease(Order storage order) private {
        order.status = OrderStatus.Completed;

        if (order.assetType == AssetType.ERC20) {
            _releaseERC20(order);
        } else if (order.assetType == AssetType.ERC721) {
            IERC721(order.assetAddress).safeTransferFrom(contractAddress, order.buyer, order.assetId);
        } else if (order.assetType == AssetType.ERC1155) {
            IERC1155(order.assetAddress).safeTransferFrom(
                contractAddress, 
                order.buyer, 
                order.assetId, 
                order.assetAmount, 
                ""
            );
        }
    }

    function _releaseERC20(Order storage order) private {
        uint256 platformFee = (order.assetAmount * order.orderFeePercent) / 10000;
        uint256 amountForBuyer = order.assetAmount - platformFee;
        
        if (platformFee != 0) {
            IERC20Upgradeable(order.assetAddress).safeTransfer(feeAddress, platformFee);
        }
        
        IERC20Upgradeable(order.assetAddress).safeTransfer(order.buyer, amountForBuyer);
    }

    function _updateTradeStats(Order storage order) private {
        userData[order.seller].successfulTrades++;
        userData[order.buyer].successfulTrades++;
    }

    function cancelOrder(uint256 _orderId) external payable whenNotPaused nonReentrant {
        if (!(!userData[msg.sender].blacklisted)) revert ErrPenggunaDiblokir();

        if (paused()) revert ContractPaused();

        if (msg.sender == trustedForwarder) {
            if (!(relayers[msg.sender])) revert ErrForwarderTidakTerdaftarSebagaiRelayer();
            require(_nonces[abi.decode(msg.data[msg.data.length - 20 :], (address))] == _getNonceFromMsgData(), "PUYOK: Nonce tidak valid atau sudah digunakan.");
            _nonces[abi.decode(msg.data[msg.data.length - 20 :], (address))]++;
        }

        Order storage order = orders[_orderId];
        if (msg.sender != order.seller && msg.sender != owner()) revert UnauthorizedAccess();
        if (!(order.status == OrderStatus.Active || order.status == OrderStatus.Locked)) revert ErrOrderYangSudahSelesaiTidakBisaDibatalkan();

        if (msg.sender == order.seller && order.status == OrderStatus.Locked) {
            if (!(block.timestamp >= order.lockedAt + 1 hours)) revert ErrHanyaBisaDibatalkanSetelah1Jam();
        }

        order.status = OrderStatus.Cancelled;

        if (order.assetType == AssetType.ERC20) {
            IERC20Upgradeable(order.assetAddress).safeTransfer(order.seller, order.assetAmount);
        } else if (order.assetType == AssetType.ERC721) {
            IERC721(order.assetAddress).safeTransferFrom(contractAddress, order.seller, order.assetId);
        } else if (order.assetType == AssetType.ERC1155) {
            IERC1155(order.assetAddress).safeTransferFrom(contractAddress, order.seller, order.assetId, order.assetAmount, "");
        }

        emit OrderCancelled(_orderId, msg.sender);
    }

    /// @notice Membatalkan order yang sudah kadaluarsa secara otomatis
    /// @param _orderId ID order yang akan dibatalkan
    function autoCancelExpiredOrder(uint256 _orderId) public payable whenNotPaused nonReentrant {
        if (paused()) revert ContractPaused();

        Order storage order = orders[_orderId];
        if (!(order.status == OrderStatus.Active)) revert ErrOrderTidakAktifAtauSudahDiproses();
        if (!(block.timestamp >= order.deadline + 1)) revert ErrOrderBelumKadaluarsa();

        order.status = OrderStatus.Cancelled;

        if (order.assetType == AssetType.ERC20) {
            IERC20Upgradeable(order.assetAddress).safeTransfer(order.seller, order.assetAmount);
        } else if (order.assetType == AssetType.ERC721) {
            IERC721(order.assetAddress).safeTransferFrom(contractAddress, order.seller, order.assetId);
        } else if (order.assetType == AssetType.ERC1155) {
            IERC1155(order.assetAddress).safeTransferFrom(contractAddress, order.seller, order.assetId, order.assetAmount, "");
        }

        emit OrderCancelled(_orderId, address(0)); // cancelledBy address(0) jika otomatis
    }


    // === FUNGSI MEKANISME SENGKETA ===

    /// @notice Struct for dispute voting mechanism
    struct Dispute {
        uint256 orderId;
        address raiser;
        string reason;
        uint256 raisedAt;
        address[] voters;
        mapping(address => bool) votes;
        mapping(address => bool) hasVoted; // NEW: prevent double voting
        bool resolved;
    }
    mapping(uint256 => Dispute) public disputes;

    function raiseDispute(uint256 _orderId, string calldata _reason) external payable whenNotPaused nonReentrant {
        if (!(!userData[msg.sender].blacklisted)) revert ErrPenggunaDiblokir();
        if (bytes(_reason).length == 0) revert InvalidInput("Dispute reason cannot be empty");
        if (bytes(_reason).length >= 501) revert StringTooLong("reason", 500);

        if (msg.sender == trustedForwarder) {
            if (!(relayers[msg.sender])) revert ErrForwarderTidakTerdaftarSebagaiRelayer();
            require(_nonces[abi.decode(msg.data[msg.data.length - 20 :], (address))] == _getNonceFromMsgData(), "PUYOK: Nonce tidak valid atau sudah digunakan.");
            _nonces[abi.decode(msg.data[msg.data.length - 20 :], (address))]++;
        }

        Order storage order = orders[_orderId];
        if (!(order.status == OrderStatus.Locked)) revert ErrSengketaHanyaBisaDiajukanUntukOrderLocked();
        if (!(msg.sender == order.seller || msg.sender == order.buyer)) revert ErrHanyaPenjualAtauPembeliYangBisaMengajukanSengketa();

        order.status = OrderStatus.Disputed;
        disputeReason[_orderId] = _reason;

        // Voting mechanism
        Dispute storage dispute = disputes[_orderId];
        dispute.orderId = _orderId;
        dispute.raiser = msg.sender;
        dispute.reason = _reason;
        dispute.raisedAt = block.timestamp;
        dispute.resolved = false;

        emit DisputeRaised(_orderId, msg.sender, _reason);
    }

    /// @notice Vote on dispute
    function voteOnDispute(uint256 _orderId, bool _support) external payable whenNotPaused nonReentrant {
        Dispute storage dispute = disputes[_orderId];
        if (!(!dispute.resolved)) revert ErrSengketaSudahDiselesaikan();
        if (!(block.timestamp <= dispute.raisedAt + 7 days)) revert ErrMasaVotingSudahBerakhir();
        require(!dispute.hasVoted[msg.sender], "Already voted");
        dispute.hasVoted[msg.sender] = true;
        dispute.votes[msg.sender] = _support;
        dispute.voters.push(msg.sender);
        emit AdminAction(
            msg.sender,
            actionId("VoteOnDispute"),
            "VoteOnDispute",
            bytes.concat(
                abi.encodePacked(_orderId),
                abi.encodePacked(_support)
            )
        );
    }

    /// @notice Resolve dispute based on votes
    function resolveDispute(uint256 _orderId) external payable onlyOwner nonReentrant {
        Dispute storage dispute = disputes[_orderId];
        if (!(!dispute.resolved)) revert ErrSengketaSudahDiselesaikan();
        if (!(block.timestamp >= dispute.raisedAt + 7 days + 1)) revert ErrMasaVotingBelumBerakhir();

        uint256 yesVotes;
        uint256 votersLength = dispute.voters.length;
        for (uint256 i; i < votersLength;) {
            if (dispute.votes[dispute.voters[i]]) {
                yesVotes++;
            }
            unchecked { ++i; }
        }
        bool refundToBuyer = yesVotes > votersLength >> 1;

        // FIX: Retrieve order from mapping
        Order storage order = orders[_orderId];

        if (refundToBuyer) {
            order.status = OrderStatus.Completed;

            if (order.assetType == AssetType.ERC20) {
                IERC20Upgradeable(order.assetAddress).safeTransfer(order.buyer, order.assetAmount);
            } else if (order.assetType == AssetType.ERC721) {
                IERC721(order.assetAddress).safeTransferFrom(contractAddress, order.buyer, order.assetId);
            } else if (order.assetType == AssetType.ERC1155) {
                IERC1155(order.assetAddress).safeTransferFrom(contractAddress, order.buyer, order.assetId, order.assetAmount, "");
            }
        } else {
            order.status = OrderStatus.Refunded;

            if (order.assetType == AssetType.ERC20) {
                IERC20Upgradeable(order.assetAddress).safeTransfer(order.seller, order.assetAmount);
            } else if (order.assetType == AssetType.ERC721) {
                IERC721(order.assetAddress).safeTransferFrom(contractAddress, order.seller, order.assetId);
            } else if (order.assetType == AssetType.ERC1155) {
                IERC1155(order.assetAddress).safeTransferFrom(contractAddress, order.seller, order.assetId, order.assetAmount, "");
            }
        }
        
        delete disputeReason[_orderId];

        emit DisputeResolved(_orderId, msg.sender, refundToBuyer ? "Refund to buyer" : "Return to seller",         keccak256(bytes.concat(
            abi.encodePacked(block.timestamp),
            abi.encodePacked(msg.sender),
            abi.encodePacked(_orderId)
        )));
    }

    /// @notice Emergency withdraw ERC20 tokens by owner. Recommended: implement timelock/multisig for extra security.
    /// @param token ERC20 token address
    /// @param to recipient address
    /// @param amount amount to withdraw
    function emergencyWithdrawERC20(address token, address to, uint256 amount) external payable onlyOwner /* consider timelock/multisig */ {
        if (token == address(0)) revert ErrAuto5();
        if (to == address(0)) revert InvalidInput("Recipient required");
        if (!(amount != 0)) revert ErrJumlahHarusLebihDariNol();

        uint256 balance = IERC20Upgradeable(token).balanceOf(contractAddress);
        if (!(balance >= amount)) revert ErrSaldoTidakCukup();

        IERC20Upgradeable(token).safeTransfer(to, amount);

        emit EmergencyWithdrawal(token, to, amount);
    }

    /// @notice Emergency withdraw ERC721 tokens by owner. Recommended: implement timelock/multisig for extra security.
    /// @param token ERC721 token address
    /// @param to recipient address
    /// @param tokenId NFT tokenId to withdraw
    function emergencyWithdrawERC721(address token, address to, uint256 tokenId) external payable onlyOwner /* consider timelock/multisig */ {
        if (token == address(0)) revert ErrAuto5();
        if (to == address(0)) revert InvalidInput("Recipient required");
        if (!(tokenId != 0)) revert ErrTokenidHarusLebihDariNol();

        // Pastikan kontrak ini adalah pemilik tokenId yang ingin ditarik
        if (IERC721(token).ownerOf(tokenId) != contractAddress) revert InvalidInput("Not token owner");

        IERC721(token).safeTransferFrom(contractAddress, to, tokenId);

        emit EmergencyWithdrawal(token, to, tokenId);
    }

    /// @notice Emergency withdraw ERC1155 tokens by owner. Recommended: implement timelock/multisig for extra security.
    /// @param token ERC1155 token address
    /// @param to recipient address
    /// @param id token id
    /// @param amount amount to withdraw
    function emergencyWithdrawERC1155(address token, address to, uint256 id, uint256 amount) external payable onlyOwner /* consider timelock/multisig */ {
        if (token == address(0)) revert ErrAuto5();
        if (to == address(0)) revert InvalidInput("Recipient required");
        if (!(id != 0)) revert ErrIdTokenHarusLebihDariNol();
        if (!(amount != 0)) revert ErrJumlahHarusLebihDariNol();

        uint256 balance = IERC1155(token).balanceOf(contractAddress, id);
        if (!(balance >= amount)) revert ErrSaldoTidakCukup();

        IERC1155(token).safeTransferFrom(contractAddress, to, id, amount, "");

        emit EmergencyWithdrawal(token, to, amount);
    }

    /// @notice Emergency withdraw ETH by owner. Recommended: implement timelock/multisig for extra security.
    /// @param to recipient address
    function emergencyWithdrawETH(address payable to) external payable onlyOwner /* consider timelock/multisig */ {
        if (to == address(0)) revert InvalidInput("Recipient required");

        uint256 balance = selfbalance();
        if (!(balance != 0)) revert ErrTidakAdaSaldoEthYangBisaDitarik();

        (bool success, ) = to.call{value: balance}("");
        if (!(success)) revert ErrGagalMentransferEth();
    }

    /// @notice UUPS upgrade authorization. Make sure upgrade process is tested and secure.
    /// @param newImplementation address of new contract implementation
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {
        // ...existing code...
    }

    /// @notice Batch create orders. For large batches, consider off-chain batching and only execute final result on-chain.
    /// @param inputs Array of OrderInput structs
    function batchCreateOrders(OrderInput[] calldata inputs) external whenNotPaused {
        if (inputs.length == 0) revert EmptyArray("No orders to create");
        uint256 __len_i = inputs.length;
        for (uint256 i; i < __len_i;) {
            // These functions are visible in scope
            if (inputs[i].assetType == AssetType.ERC721) {
                createOrderERC721(inputs[i]);
            } else if (inputs[i].assetType == AssetType.ERC20) {
                createOrderERC20(inputs[i]);
            } else if (inputs[i].assetType == AssetType.ERC1155) {
                createOrderERC1155(inputs[i]);
            }
            unchecked { ++i; }
        }
    }

    /// @notice Batch lock orders. For large batches, consider off-chain batching and only execute final result on-chain.
    /// @param orderIds Array of order IDs
    function batchLockOrders(uint256[] calldata orderIds) external whenNotPaused {
        if (orderIds.length == 0) revert EmptyArray("No orders to lock");
        uint256 __len_i = orderIds.length;
        for (uint256 i; i < __len_i;) {
            lockOrderForPayment(orderIds[i]);
            unchecked { ++i; }
        }
    }

    /// @notice Transfer NFT (ERC721/ERC1155) with royalty payment in ETH.
    /// @param nftAddress Alamat kontrak NFT.
    /// @param tokenId ID token NFT.
    /// @param to Alamat penerima.
    /// @param salePrice Harga penjualan (untuk kalkulasi royalti).
    /// @param isERC1155 True jika NFT adalah ERC1155, false jika ERC721.
    function transferNFTWithRoyalty(
        address nftAddress,
        uint256 tokenId,
        address to,
        uint256 salePrice,
        bool isERC1155
    ) external payable onlyOwner nonReentrant {
        if (nftAddress == address(0)) revert InvalidInput("NFT address required");
        if (to == address(0)) revert InvalidInput("Recipient required");

        if (isERC1155) {
            // Transfer ERC1155 (jumlah 1, bisa diubah sesuai kebutuhan)
            IERC1155(nftAddress).safeTransferFrom(contractAddress, to, tokenId, 1, "");
        } else {
            // Transfer ERC721
            IERC721(nftAddress).safeTransferFrom(contractAddress, to, tokenId);
        }

        // Mendapatkan informasi royalti
        (address royaltyReceiver, uint256 royaltyAmount) = IERC2981(nftAddress).royaltyInfo(tokenId, salePrice);

        // If royalty exists attempt to pay from contract balance; emit event instead of reverting if failed
        if (royaltyReceiver != address(0) && royaltyAmount != 0) {
            if (selfbalance() >= royaltyAmount) {
                (bool sent, ) = royaltyReceiver.call{value: royaltyAmount}("");
                if (!sent) {
                    emit RoyaltyPayoutFailed(nftAddress, tokenId, royaltyReceiver, royaltyAmount);
                }
            } else {
                emit RoyaltyPayoutFailed(nftAddress, tokenId, royaltyReceiver, royaltyAmount);
            }
        }
    }

    // helper untuk membuat action id:
    function actionId(string memory name) internal pure returns (bytes32) {
        return keccak256(bytes(name));
    }

    // Receive ETH
    receive() external payable {}

    // === Config setters with events ===
    function setTrustedForwarder(address fwd) external payable onlyOwner {
        if (fwd == address(0)) revert InvalidInput("Invalid forwarder");
        trustedForwarder = fwd;
        emit TrustedForwarderSet(fwd);
    }
    function setRelayer(address r, bool status) external payable onlyOwner {
        relayers[r] = status;
        emit RelayerUpdated(r, status);
    }
    function setFeeAddress(address newAddr) external payable onlyOwner {
        if (newAddr == address(0)) revert InvalidInput("Invalid address");
        feeAddress = newAddr;
        emit FeeAddressUpdated(newAddr);
    }
    function setFeePercent(uint256 newPct) external payable onlyOwner {
        if (newPct >= 1001) revert InvalidInput("Fee cannot exceed 10%"); // Using custom error
        if (feePercent != newPct) {
            feePercent = newPct;
            emit FeePercentUpdated(newPct);
        }
    }

    // Example of using custom errors for access control
    function sensitiveFunction() external {
        if (msg.sender != owner()) revert UnauthorizedAccess(); // Using custom error
        // Function logic
    }

    // Example of using shorter require messages
    function someFunction() external {
        require(msg.sender != address(0), "Short error message"); // Shortened message
    }

    // === CIRCUIT BREAKER MODIFIER ===
    
    modifier whenNotEmergency() {
        require(!emergencyStop, "Contract is in emergency mode");
        _;
    }
    
    modifier rateLimited() {
        UserData storage user = userData[msg.sender];
        require(block.timestamp >= user.lastActionTime + RATE_LIMIT_PERIOD || 
                user.actionCount < MAX_ACTIONS_PER_PERIOD, "Rate limit exceeded");
        
        if (block.timestamp >= user.lastActionTime + RATE_LIMIT_PERIOD) {
            user.actionCount = 0;
            user.lastActionTime = block.timestamp;
        }
        
        user.actionCount++;
        _;
    }
    
    modifier onlyRole(bytes32 role) {
        require(roles[role][msg.sender], "AccessControl: sender does not have role");
        _;
    }
    
    // === CIRCUIT BREAKER FUNCTIONS ===
    
    /// @notice Trigger emergency stop
    function triggerEmergencyStop() external {
        require(msg.sender == circuitBreaker, "Only circuit breaker can trigger");
        emergencyStop = true;
        emit EmergencyStopTriggered(msg.sender);
    }
    
    /// @notice Resume normal operation
    function resumeNormalOperation() external {
        require(msg.sender == circuitBreaker, "Only circuit breaker can resume");
        emergencyStop = false;
        emit NormalOperationResumed(msg.sender);
    }
    
    // === TIMELOCK FUNCTIONS ===
    
    /// @notice Schedule an admin action with timelock
    function scheduleTimelockAction(string memory action, bytes memory data) external payable onlyOwner {
        bytes32 actionHash = keccak256(bytes.concat(
            abi.encodePacked(action),
            data,
            abi.encodePacked(block.timestamp)
        ));
        timelock.pendingActions[actionHash] = block.timestamp + timelock.delay;
        
        emit TimelockActionScheduled(actionHash, action, block.timestamp + TIMELOCK_DELAY);
    }
    
    /// @notice Execute a scheduled timelock action
    function executeTimelockAction(string memory action, bytes memory data) external payable onlyOwner {
        bytes32 actionHash = keccak256(bytes.concat(
            abi.encodePacked(action),
            data,
            abi.encodePacked(block.timestamp - timelock.delay)
        ));
        
        if (timelock.pendingActions[actionHash] == 0) revert ActionNotScheduled();
        if (block.timestamp < timelock.pendingActions[actionHash]) revert TimelockNotExpired();
        if (timelock.executedActions[actionHash]) revert ActionAlreadyExecuted();
        
        timelock.executedActions[actionHash] = true;
        delete timelock.pendingActions[actionHash];
        
        emit TimelockActionExecuted(actionHash, msg.sender);
        
        // Execute the action based on the action string
        if (keccak256(bytes(action)) == keccak256(bytes("setFeePercent"))) {
            uint256 newPercent = abi.decode(data, (uint256));
            _setFeePercent(newPercent);
        }
        // Add more actions as needed
    }
    
    /// @notice Internal function to set fee percent (called by timelock)
    function _setFeePercent(uint256 newPct) private {
        if (newPct >= 1001) revert InvalidInput("Fee cannot exceed 10%");
        if (feePercent != newPct) {
            feePercent = newPct;
            emit FeePercentUpdated(newPct);
        }
    }
    
    // === ENHANCED VALIDATION FUNCTIONS ===
    
    /// @notice Validate string for valid ASCII characters
    function _isValidString(string memory str) private pure returns (bool) {
        bytes memory b = bytes(str);
        for (uint i; i < b.length;) {
            if (b[i] < 0x20 || b[i] > 0x7E) {
                return false; // Hanya karakter ASCII yang diizinkan
            }
            unchecked { ++i; }
        }
        return true;
    }
    
    /// @notice Enhanced order input validation
    function _validateOrderInputEnhanced(OrderInput calldata input) private view {
        // Validasi yang sudah ada...
        _validateOrderInput(input);
        
        // TAMBAHAN: Validasi harga minimum
        require(input.priceInIDR > MIN_PRICE - 1, "Harga minimum 1000 IDR");
        
        // TAMBAHAN: Validasi deadline maksimum
        if (input.deadline != 0 && input.deadline > block.timestamp + (MAX_DEADLINE_DAYS * 1 days)) revert InvalidInput("Deadline maksimal 30 hari");
        
        // TAMBAHAN: Validasi karakter khusus pada string
        require(_isValidString(input.notes), "Notes mengandung karakter tidak valid");
        require(_isValidString(input.paymentMethod), "Payment method mengandung karakter tidak valid");
    }
    
    // === ROLE MANAGEMENT FUNCTIONS ===
    
    /// @notice Grant role to an account
    function grantRole(bytes32 role, address account) external payable onlyOwner {
        roles[role][account] = true;
        emit RoleGranted(role, account, msg.sender);
    }
    
    /// @notice Revoke role from an account
    function revokeRole(bytes32 role, address account) external payable onlyOwner {
        roles[role][account] = false;
        emit RoleRevoked(role, account, msg.sender);
    }
    
    /// @notice Check if account has role
    function hasRole(bytes32 role, address account) external view returns (bool) {
        return roles[role][account];
    }
}