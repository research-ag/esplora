// Tests for Json: each writer against blockstream.info's answers for
// mainnet blocks 0, 100002 and 100005 and their transactions (the blocks
// and block statuses fetched 2026-12-07; the txids, tx status and Merkle
// proofs are the ones research-ag/block-explorer's test/Esplora.test.mo
// has), verbatim but where this package differs on purpose (the
// difficulty's decimals; a null field left out, see Types.Block), which
// each test names.

import { test; suite; expect } "mo:test";
import Array "mo:core/Array";
import Blob "mo:core/Blob";
import Iter "mo:core/Iter";
import Nat "mo:core/Nat";
import Nat64 "mo:core/Nat64";
import Runtime "mo:core/Runtime";
import Text "mo:core/Text";

import Sha256 "mo:sha2/Sha256";

import Address "mo:bitcoin-primitives/Address";
import Header "mo:bitcoin-primitives/Header";
import BitcoinTx "mo:bitcoin-primitives/Tx";

import Json "../src/Json";
import Types "../src/Types";
import F "fixtures/CoinbaseTxs";
import S "fixtures/SpendingTxs";

// Display hex -> internal bytes.
func internal(hex : Text) : Blob = Header.reverse32(Header.hexToBlob(hex));

func utf8(b : Blob) : Text = switch (b.decodeUtf8()) {
  case (?t) t;
  case null "<not UTF-8>";
};

// --- Blockstream's answers ------------------------------------------------

let B100002_BLOCK = "{\"id\":\"0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af\",\"height\":100002,\"version\":1,\"timestamp\":1293625051,\"tx_count\":9,\"size\":3054,\"weight\":12216,\"merkle_root\":\"2fda58e5959b0ee53c5253da9b9f3c0c739422ae04946966991cf55895287552\",\"previousblockhash\":\"00000000000080b66c911bd5ba14a74260057311eaeb1982802f7010f1a9f090\",\"mediantime\":1293623406,\"nonce\":2478813466,\"bits\":453281356,\"difficulty\":14484.162361225399}";
let B100002_STATUS = "{\"in_best_chain\":true,\"height\":100002,\"next_best\":\"000000000002a0a74129007b1481d498d0ff29725e9f403837d517683abac5e1\"}";
let GENESIS_BLOCK = "{\"id\":\"000000000019d6689c085ae165831e934ff763ae46a2a6c172b3f1b60a8ce26f\",\"height\":0,\"version\":1,\"timestamp\":1231006505,\"tx_count\":1,\"size\":285,\"weight\":1140,\"merkle_root\":\"4a5e1e4baab89f3a32518a88c31bc87f618f76673e2cc77ab2127b7afdeda33b\",\"previousblockhash\":null,\"mediantime\":1231006505,\"nonce\":2083236893,\"bits\":486604799,\"difficulty\":1.0}";
let GENESIS_STATUS = "{\"in_best_chain\":true,\"height\":0,\"next_best\":\"00000000839a8e6886ab5951d76f411475428afc90947ee320161bbf18eb6048\"}";
// The tip when fetched (block 979,153, 00000000000000000000cea04e468c43e8f9527097d5f7217c32e32a399b4a0e),
// and a hash off the best chain (electrs answers a fork block and an
// unknown hash alike), both 2026-12-07.
let TIP_STATUS = "{\"in_best_chain\":true,\"height\":979153,\"next_best\":null}";
let OFF_CHAIN_STATUS = "{\"in_best_chain\":false,\"height\":null,\"next_best\":null}";

let B100002_TXIDS = "[\"ef1d870d24c85b89d92ad50f4631026f585d6a34e972eaf427475e5d60acf3a3\",\"f9fc751cb7dc372406a9f8d738d5e6f8f63bab71986a39cf36ee70ee17036d07\",\"db60fb93d736894ed0b86cb92548920a3fe8310dd19b0da7ad97e48725e1e12e\",\"220ebc64e21abece964927322cba69180ed853bb187fbc6923bac7d010b9d87a\",\"71b3dbaca67e9f9189dad3617138c19725ab541ef0b49c05a94913e9f28e3f4e\",\"fe305e1ed08212d76161d853222048eea1f34af42ea0e197896a269fbf8dc2e0\",\"21d2eb195736af2a40d42107e6abd59c97eb6cffd4a5a7a7709e86590ae61987\",\"dd1fd2a6fc16404faf339881a90adbde7f4f728691ac62e8f168809cdfae1053\",\"74d681e0e03bafa802c8aa084379aa98d9fcd632ddc2ed9782b586ec87451f20\"]";
let B100002_TX_STATUS = "{\"confirmed\":true,\"block_height\":100002,\"block_hash\":\"0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af\",\"block_time\":1293625051}";
// `/tx/:txid/merkle-proof` at positions 0, 4, 7 and 8 of block 100002, and
// the one of block 100005 (one transaction).
let B100002_PROOFS : [(Nat, [Text], Text)] = [
  (0, ["f9fc751cb7dc372406a9f8d738d5e6f8f63bab71986a39cf36ee70ee17036d07", "4a081b6fc84b3ff52a42c14b5f06a6b9dde6908984a4439814c186c139b32d52", "ca837db5ad733692f334145b3b9fdaca53e557a71da71d5110dc6c31f09f1889", "dbcfb7f7721e0110ade91481e63155b9f22d11d4fa550bc36f6d15af382c39ac"], "{\"block_height\":100002,\"merkle\":[\"f9fc751cb7dc372406a9f8d738d5e6f8f63bab71986a39cf36ee70ee17036d07\",\"4a081b6fc84b3ff52a42c14b5f06a6b9dde6908984a4439814c186c139b32d52\",\"ca837db5ad733692f334145b3b9fdaca53e557a71da71d5110dc6c31f09f1889\",\"dbcfb7f7721e0110ade91481e63155b9f22d11d4fa550bc36f6d15af382c39ac\"],\"pos\":0}"),
  (4, ["fe305e1ed08212d76161d853222048eea1f34af42ea0e197896a269fbf8dc2e0", "90cc82a0c3be470a3f8b67333bf5dce1ba11bb05ced7f0cbbe89cc183cfe0103", "aafa5c66ce7ad11e5a376c8644ca1c57fc77c05059791b8c0b1ccdf14c37f25e", "dbcfb7f7721e0110ade91481e63155b9f22d11d4fa550bc36f6d15af382c39ac"], "{\"block_height\":100002,\"merkle\":[\"fe305e1ed08212d76161d853222048eea1f34af42ea0e197896a269fbf8dc2e0\",\"90cc82a0c3be470a3f8b67333bf5dce1ba11bb05ced7f0cbbe89cc183cfe0103\",\"aafa5c66ce7ad11e5a376c8644ca1c57fc77c05059791b8c0b1ccdf14c37f25e\",\"dbcfb7f7721e0110ade91481e63155b9f22d11d4fa550bc36f6d15af382c39ac\"],\"pos\":4}"),
  (7, ["21d2eb195736af2a40d42107e6abd59c97eb6cffd4a5a7a7709e86590ae61987", "3355f448dc584f88bfa0428e514557c17acce173456e2ce77d2f1a6b9f4803d4", "aafa5c66ce7ad11e5a376c8644ca1c57fc77c05059791b8c0b1ccdf14c37f25e", "dbcfb7f7721e0110ade91481e63155b9f22d11d4fa550bc36f6d15af382c39ac"], "{\"block_height\":100002,\"merkle\":[\"21d2eb195736af2a40d42107e6abd59c97eb6cffd4a5a7a7709e86590ae61987\",\"3355f448dc584f88bfa0428e514557c17acce173456e2ce77d2f1a6b9f4803d4\",\"aafa5c66ce7ad11e5a376c8644ca1c57fc77c05059791b8c0b1ccdf14c37f25e\",\"dbcfb7f7721e0110ade91481e63155b9f22d11d4fa550bc36f6d15af382c39ac\"],\"pos\":7}"),
  (8, ["74d681e0e03bafa802c8aa084379aa98d9fcd632ddc2ed9782b586ec87451f20", "bb8db5f1d687839cc15a875e321ffb910d1c62d9280c1e4089122544c3528a13", "e7413bdf2c1215c3983536a62b1e210d9006a789cdc1427ccb4bb347745e52fc", "660af9921e9e17eba1106409c93aeec1b390bff99b0c25499da1b9c0e9aa56bc"], "{\"block_height\":100002,\"merkle\":[\"74d681e0e03bafa802c8aa084379aa98d9fcd632ddc2ed9782b586ec87451f20\",\"bb8db5f1d687839cc15a875e321ffb910d1c62d9280c1e4089122544c3528a13\",\"e7413bdf2c1215c3983536a62b1e210d9006a789cdc1427ccb4bb347745e52fc\",\"660af9921e9e17eba1106409c93aeec1b390bff99b0c25499da1b9c0e9aa56bc\"],\"pos\":8}"),
];
let B100005_PROOF = "{\"block_height\":100005,\"merkle\":[],\"pos\":0}";

// --- Records --------------------------------------------------------------

let B100002 : Types.Block = {
  id = internal("0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af");
  height = 100_002;
  version = 1;
  timestamp = 1_293_625_051;
  txCount = ?9;
  size = ?3_054;
  weight = ?12_216;
  merkleRoot = internal("2fda58e5959b0ee53c5253da9b9f3c0c739422ae04946966991cf55895287552");
  previousBlockHash = ?internal("00000000000080b66c911bd5ba14a74260057311eaeb1982802f7010f1a9f090");
  mediantime = 1_293_623_406;
  nonce = 2_478_813_466;
  bits = 453_281_356;
  fees = null;
};

let GENESIS : Types.Block = {
  id = internal("000000000019d6689c085ae165831e934ff763ae46a2a6c172b3f1b60a8ce26f");
  height = 0;
  version = 1;
  timestamp = 1_231_006_505;
  txCount = ?1;
  size = ?285;
  weight = ?1_140;
  merkleRoot = internal("4a5e1e4baab89f3a32518a88c31bc87f618f76673e2cc77ab2127b7afdeda33b");
  previousBlockHash = null;
  mediantime = 1_231_006_505;
  nonce = 2_083_236_893;
  bits = 486_604_799;
  fees = null;
};

// Blockstream's block 100002 with this package's difficulty.
let B100002_JSON = B100002_BLOCK.replace(#text "\"difficulty\":14484.162361225399", "\"difficulty\":14484.16236122");

suite(
  "Json: blocks",
  func() {
    test(
      "block 100002 is blockstream.info's, but for the difficulty's decimals",
      func() {
        expect.text(Json.block(B100002)).equal(B100002_JSON);
      },
    );

    test(
      "genesis: no previousblockhash (electrs writes null), difficulty 1.00000000",
      func() {
        let want = GENESIS_BLOCK.replace(#text "\"previousblockhash\":null,", "").replace(#text "\"difficulty\":1.0}", "\"difficulty\":1.00000000}");
        expect.text(Json.block(GENESIS)).equal(want);
      },
    );

    test(
      "an unknown tx_count, size or weight is left out, each on its own",
      func() {
        let noBody = B100002_JSON.replace(#text "\"tx_count\":9,", "").replace(#text "\"size\":3054,\"weight\":12216,", "");
        expect.text(Json.block({ B100002 with txCount = null; size = null; weight = null })).equal(noBody);
        let noSize = B100002_JSON.replace(#text "\"size\":3054,\"weight\":12216,", "");
        expect.text(Json.block({ B100002 with size = null; weight = null })).equal(noSize);
        let noCount = B100002_JSON.replace(#text "\"tx_count\":9,", "");
        expect.text(Json.block({ B100002 with txCount = null })).equal(noCount);
        expect.text(Json.block({ B100002 with weight = null })).equal(B100002_JSON.replace(#text "\"weight\":12216,", ""));
      },
    );

    test(
      "blocks: the objects in the order given, comma-separated",
      func() {
        expect.text(Json.blocks([B100002, GENESIS].values())).equal("[" # Json.block(B100002) # "," # Json.block(GENESIS) # "]");
        expect.text(Json.blocks([GENESIS].values())).equal("[" # Json.block(GENESIS) # "]");
        expect.text(Json.blocks(Iter.empty<Types.Block>())).equal("[]");
      },
    );

    test(
      "difficulty: 8 decimals, rounded down",
      func() {
        expect.text(Json.difficulty(0x1d00ffff)).equal("1.00000000");
        expect.text(Json.difficulty(453_281_356)).equal("14484.16236122"); // electrs: 14484.162361225399
        expect.text(Json.difficulty(0x1d00f000)).equal("1.06665039"); // 65535 / 61440 = 1.066650390625
        expect.text(Json.difficulty(0x1d000000)).equal("0.00000000"); // a zero target
      },
    );

    test(
      "block status is blockstream.info's: below the tip, the tip, off the best chain",
      func() {
        expect.text(Json.blockStatus({ inBestChain = true; height = ?100_002; nextBest = ?internal("000000000002a0a74129007b1481d498d0ff29725e9f403837d517683abac5e1") })).equal(B100002_STATUS);
        expect.text(Json.blockStatus({ inBestChain = true; height = ?0; nextBest = ?internal("00000000839a8e6886ab5951d76f411475428afc90947ee320161bbf18eb6048") })).equal(GENESIS_STATUS);
        expect.text(Json.blockStatus({ inBestChain = true; height = ?979_153; nextBest = null })).equal(TIP_STATUS);
        expect.text(Json.blockStatus({ inBestChain = false; height = null; nextBest = null })).equal(OFF_CHAIN_STATUS);
      },
    );

    test(
      "txids: block 100002's are blockstream.info's; one, and none",
      func() {
        let ids = B100002_TXIDS.trimStart(#char '[').trimEnd(#char ']').split(#char ',').map(func(t : Text) : Blob = internal(t.trim(#char '\"'))).toArray();
        assert ids.size() == 9;
        expect.text(utf8(Json.txids(ids))).equal(B100002_TXIDS);
        expect.text(utf8(Json.txids([ids[4]]))).equal("[\"71b3dbaca67e9f9189dad3617138c19725ab541ef0b49c05a94913e9f28e3f4e\"]");
        expect.text(utf8(Json.txids([]))).equal("[]");
      },
    );
  },
);

suite(
  "Json: transactions",
  func() {
    test(
      "tx status is blockstream.info's, confirmed and unconfirmed",
      func() {
        let s : Types.TxStatus = #confirmed {
          blockHeight = 100_002;
          blockHash = internal("0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af");
          blockTime = 1_293_625_051;
        };
        expect.text(Json.txStatus(s)).equal(B100002_TX_STATUS);
        expect.text(Json.txStatus(#unconfirmed)).equal("{\"confirmed\":false}");
      },
    );

    test(
      "merkle proofs are blockstream.info's, an empty branch included",
      func() {
        for ((pos, merkle, want) in B100002_PROOFS.values()) {
          let p : Types.MerkleProof = { blockHeight = 100_002; merkle = merkle.map(internal); pos };
          expect.text(Json.merkleProof(p)).equal(want);
        };
        expect.text(Json.merkleProof({ blockHeight = 100_005; merkle = []; pos = 0 })).equal(B100005_PROOF);
      },
    );
  },
);

suite(
  "Json.tx",
  func() {
    let sha = Sha256.new(#sha256);

    // The record for a coinbase of `fixtures/CoinbaseTxs.mo`, its txid
    // computed from the bytes.
    func coinbase(height : Nat, blockHash : Text, blockTime : Nat32, hex : Text) : Types.Tx {
      let raw = Header.hexToBlob(hex);
      let tx = switch (BitcoinTx.parse(raw)) {
        case (#ok t) t;
        case (#err e) Runtime.trap("fixture at " # height.toText() # ": " # e);
      };
      {
        txid = BitcoinTx.txid(sha, raw, tx);
        tx;
        prevouts = [];
        fee = 0;
        status = #confirmed { blockHeight = height; blockHash = internal(blockHash); blockTime };
      };
    };

    test(
      "coinbases are blockstream.info's, byte for byte",
      func() {
        for ((height, blockHash, blockTime, hex, want) in F.COINBASES.values()) {
          expect.text(Json.tx(Address.MAINNET, coinbase(height, blockHash, blockTime, hex))).equal(want);
        };
      },
    );

    test(
      "an unconfirmed status and a non-coinbase input are written as such",
      func() {
        let (height, blockHash, blockTime, hex, _) = F.COINBASES[0];
        let t = coinbase(height, blockHash, blockTime, hex);
        let out = Json.tx(Address.MAINNET, { t with status = #unconfirmed });
        assert out.endsWith(#text ",\"fee\":0,\"status\":{\"confirmed\":false}}");
        // The same input spending output 0 of a transaction: not a coinbase's.
        let input = { t.tx.inputs[0] with prevVout = 0 : Nat32 };
        let other = Json.tx(Address.MAINNET, { t with tx = { t.tx with inputs = [input] } });
        assert other.contains(#text "\"is_coinbase\":false,");
        assert not other.contains(#text "\"is_coinbase\":true");
      },
    );

    test(
      "addresses follow the network",
      func() {
        // Block 841,235's coinbase pays a P2WPKH and a P2TR output.
        let ?(height, blockHash, blockTime, hex, _) = F.COINBASES.find(func(c : (Nat, Text, Nat32, Text, Text)) : Bool = c.0 == 841_235) else Runtime.trap("no 841235");
        let t = coinbase(height, blockHash, blockTime, hex);
        let main = Json.tx(Address.MAINNET, t);
        let test_ = Json.tx(Address.TESTNET, t);
        assert main.contains(#text "\"scriptpubkey_address\":\"bc1");
        assert not test_.contains(#text "\"scriptpubkey_address\":\"bc1");
        assert test_.contains(#text "\"scriptpubkey_address\":\"tb1");
      },
    );
  },
);

suite(
  "Json.tx: transactions that spend",
  func() {
    let sha = Sha256.new(#sha256);

    // The record for a transaction of `fixtures/SpendingTxs.mo`: its txid
    // from the bytes, its prevouts the fixture's, and its fee summed as a
    // server would (the inputs' prevouts less the outputs).
    func spending(height : Nat, blockHash : Text, blockTime : Nat32, hex : Text, prevouts : [(Nat, Text)]) : Types.Tx {
      let raw = Header.hexToBlob(hex);
      let tx = switch (BitcoinTx.parse(raw)) {
        case (#ok t) t;
        case (#err e) Runtime.trap("fixture at " # height.toText() # ": " # e);
      };
      let outs = prevouts.map(func((value, script) : (Nat, Text)) : ?Types.TxOut = ?{ value; script = Header.hexToBlob(script) });
      var paid = 0;
      for ((value, _) in prevouts.values()) paid += value;
      var out = 0;
      for (o in tx.outputs.values()) out += o.value.toNat();
      {
        txid = BitcoinTx.txid(sha, raw, tx);
        tx;
        prevouts = outs;
        fee = paid - out : Nat;
        status = #confirmed { blockHeight = height; blockHash = internal(blockHash); blockTime };
      };
    };

    test(
      "each kind of spend is blockstream.info's, byte for byte",
      func() {
        for ((_, height, blockHash, blockTime, hex, prevouts, want) in S.TXS.values()) {
          expect.text(Json.tx(Address.MAINNET, spending(height, blockHash, blockTime, hex, prevouts))).equal(want);
        };
      },
    );

    test(
      "the fixtures cover every inner-script case",
      func() {
        var redeemOnly = false;
        var both = false;
        var witnessOnly = false;
        for ((_, _, _, _, _, _, want) in S.TXS.values()) {
          let r = want.contains(#text "inner_redeemscript_asm");
          let w = want.contains(#text "inner_witnessscript_asm");
          if (r and not w) redeemOnly := true;
          if (r and w) both := true;
          if (w and not r) witnessOnly := true;
        };
        assert redeemOnly and both and witnessOnly;
      },
    );

    test(
      "a missing prevout is written null, with no inner scripts",
      func() {
        // P2SH-P2WSH: both inner scripts with its prevout, none without.
        let ?(_, height, blockHash, blockTime, hex, prevouts, _) = S.TXS.find(
          func(x : (Text, Nat, Text, Nat32, Text, [(Nat, Text)], Text)) : Bool = x.0.startsWith(#text "p2sh-p2wsh")
        ) else Runtime.trap("no p2sh-p2wsh fixture");
        let t = spending(height, blockHash, blockTime, hex, prevouts);
        let out = Json.tx(Address.MAINNET, { t with prevouts = [] });
        assert out.contains(#text "\"prevout\":null,");
        assert not out.contains(#text "inner_");
        assert Json.tx(Address.MAINNET, { t with prevouts = [null] }) == out;
      },
    );

    test(
      "Json.txs: an array of the transactions, in the order given",
      func() {
        let (_, h0, b0, t0, x0, p0, j0) = S.TXS[0];
        let (_, h1, b1, t1, x1, p1, j1) = S.TXS[1];
        let a = spending(h0, b0, t0, x0, p0);
        let b = spending(h1, b1, t1, x1, p1);
        expect.text(Json.txs(Address.MAINNET, [a, b].values())).equal("[" # j0 # "," # j1 # "]");
        expect.text(Json.txs(Address.MAINNET, [b].values())).equal("[" # j1 # "]");
        expect.text(Json.txs(Address.MAINNET, ([] : [Types.Tx]).values())).equal("[]");
      },
    );
  },
);

// --- Fees, addresses, UTXOs and outspends ---------------------------------
//
// blockstream.info's answers, 2026-12-08: address 14xb2HATmkBzrHf4CR2hZczEtjYpTh92d2
// has never spent and holds six outputs of 5,000,000 sat in blocks 100,002
// and 100,003; its script's scripthash; its UTXO list (electrs's order is
// its index's, and differed between two fetches); the outspends of
// 71b3dbac...3f4e (block 100,002), whose output 1 block 100,002's last
// transaction spends; and an address that has spent. mempool.space's
// `extras` of block 979,153 (`/api/v1/block/:hash`, 2026-12-08).

let ADDR_14XB = "{\"address\":\"14xb2HATmkBzrHf4CR2hZczEtjYpTh92d2\",\"chain_stats\":{\"funded_txo_count\":6,\"funded_txo_sum\":30000000,\"spent_txo_count\":0,\"spent_txo_sum\":0,\"tx_count\":6},\"mempool_stats\":{\"funded_txo_count\":0,\"funded_txo_sum\":0,\"spent_txo_count\":0,\"spent_txo_sum\":0,\"tx_count\":0}}";
let SH_14XB = "{\"chain_stats\":{\"funded_txo_count\":6,\"funded_txo_sum\":30000000,\"spent_txo_count\":0,\"spent_txo_sum\":0,\"tx_count\":6},\"mempool_stats\":{\"funded_txo_count\":0,\"funded_txo_sum\":0,\"spent_txo_count\":0,\"spent_txo_sum\":0,\"tx_count\":0},\"scripthash\":\"989cdbfec177ff64a01148755a8f5fa0c9c21ca23d90dae2f190ff5a79a2be94\"}";
let SH_UPPER_UNKNOWN = "{\"chain_stats\":{\"funded_txo_count\":0,\"funded_txo_sum\":0,\"spent_txo_count\":0,\"spent_txo_sum\":0,\"tx_count\":0},\"mempool_stats\":{\"funded_txo_count\":0,\"funded_txo_sum\":0,\"spent_txo_count\":0,\"spent_txo_sum\":0,\"tx_count\":0},\"scripthash\":\"ABCDEF0000000000000000000000000000000000000000000000000000000000\"}";
let ADDR_1BVB = "{\"address\":\"1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN2\",\"chain_stats\":{\"funded_txo_count\":5322,\"funded_txo_sum\":23643446701,\"spent_txo_count\":5321,\"spent_txo_sum\":23643445519,\"tx_count\":5448},\"mempool_stats\":{\"funded_txo_count\":0,\"funded_txo_sum\":0,\"spent_txo_count\":0,\"spent_txo_sum\":0,\"tx_count\":0}}";
let UTXOS_14XB = "[{\"txid\":\"21d2eb195736af2a40d42107e6abd59c97eb6cffd4a5a7a7709e86590ae61987\",\"vout\":0,\"status\":{\"confirmed\":true,\"block_height\":100002,\"block_hash\":\"0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af\",\"block_time\":1293625051},\"value\":5000000},{\"txid\":\"71b3dbaca67e9f9189dad3617138c19725ab541ef0b49c05a94913e9f28e3f4e\",\"vout\":0,\"status\":{\"confirmed\":true,\"block_height\":100002,\"block_hash\":\"0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af\",\"block_time\":1293625051},\"value\":5000000},{\"txid\":\"74d681e0e03bafa802c8aa084379aa98d9fcd632ddc2ed9782b586ec87451f20\",\"vout\":1,\"status\":{\"confirmed\":true,\"block_height\":100002,\"block_hash\":\"0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af\",\"block_time\":1293625051},\"value\":5000000},{\"txid\":\"b1ec9c44009147f3cee26caba45abec2610c74df9751fad14074119b5314da21\",\"vout\":0,\"status\":{\"confirmed\":true,\"block_height\":100003,\"block_hash\":\"000000000002a0a74129007b1481d498d0ff29725e9f403837d517683abac5e1\",\"block_time\":1293625258},\"value\":5000000},{\"txid\":\"971af80218684017722429be08548d1f30a2f1f220abc064380cbca5cabf7623\",\"vout\":1,\"status\":{\"confirmed\":true,\"block_height\":100003,\"block_hash\":\"000000000002a0a74129007b1481d498d0ff29725e9f403837d517683abac5e1\",\"block_time\":1293625258},\"value\":5000000},{\"txid\":\"563ea83f9641d37a36f9294d172fdb4fb86c19b0e9cac45e0b27610331138775\",\"vout\":0,\"status\":{\"confirmed\":true,\"block_height\":100003,\"block_hash\":\"000000000002a0a74129007b1481d498d0ff29725e9f403837d517683abac5e1\",\"block_time\":1293625258},\"value\":5000000}]";
let OUTSPENDS_71B3 = "[{\"spent\":false},{\"spent\":true,\"txid\":\"74d681e0e03bafa802c8aa084379aa98d9fcd632ddc2ed9782b586ec87451f20\",\"vin\":0,\"status\":{\"confirmed\":true,\"block_height\":100002,\"block_hash\":\"0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af\",\"block_time\":1293625051}}]";
let MEMPOOL_979153_EXTRAS = "{\"totalFees\":3428399,\"medianFee\":2,\"feeRange\":[0,1,1,2,3,5,119],\"reward\":315928399";

let B100002_HASH = internal("0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af");
let B100003_HASH = internal("000000000002a0a74129007b1481d498d0ff29725e9f403837d517683abac5e1");

func confirmedAt(height : Nat) : Types.TxStatus = if (height == 100_002) {
  #confirmed { blockHeight = 100_002; blockHash = B100002_HASH; blockTime = 1_293_625_051 };
} else {
  #confirmed { blockHeight = 100_003; blockHash = B100003_HASH; blockTime = 1_293_625_258 };
};

let STATS_14XB : Types.ScriptStats = { fundedTxoCount = 6; fundedTxoSum = 30_000_000; spentTxoCount = 0; spentTxoSum = 0; txCount = ?6 };
let NO_MEMPOOL : Types.ScriptStats = { fundedTxoCount = 0; fundedTxoSum = 0; spentTxoCount = 0; spentTxoSum = 0; txCount = ?0 };

suite(
  "Json: block fees",
  func() {
    test(
      "extras: mempool.space's three fee fields, in its order, after electrs's fields",
      func() {
        let fees : Types.BlockFees = { totalFees = 3_428_399; feeRange = [0, 1_000, 1_000, 2_000, 3_000, 5_000, 119_000] };
        let out = Json.block({ B100002 with fees = ?fees });
        let extras = "{\"totalFees\":3428399,\"medianFee\":2,\"feeRange\":[0,1,1,2,3,5,119]}";
        expect.text(out).equal(B100002_JSON.trimEnd(#char '}') # ",\"extras\":" # extras # "}");
        // mempool.space's extras of block 979,153 begin with the same three.
        assert MEMPOOL_979153_EXTRAS.startsWith(#text(extras.trimEnd(#char '}')));
      },
    );

    test(
      "fee rates: milli-sat/vB as sat/vB, exact, up to three decimals, no trailing zeros",
      func() {
        expect.text(Json.feeRate(0)).equal("0");
        expect.text(Json.feeRate(1)).equal("0.001");
        expect.text(Json.feeRate(1_000)).equal("1");
        expect.text(Json.feeRate(1_062)).equal("1.062"); // mempool.space: 1.062124248496994
        expect.text(Json.feeRate(1_050)).equal("1.05");
        expect.text(Json.feeRate(2_500)).equal("2.5");
        expect.text(Json.feeRate(1_005)).equal("1.005");
        expect.text(Json.feeRate(4_294_967_295)).equal("4294967.295"); // the record's saturated rate
      },
    );
  },
);

suite(
  "Json: addresses and scripts",
  func() {
    test(
      "address and scripthash summaries are blockstream.info's, keys in alphabetical order",
      func() {
        expect.text(Json.scriptSummary({ key = #address "14xb2HATmkBzrHf4CR2hZczEtjYpTh92d2"; chainStats = STATS_14XB; mempoolStats = NO_MEMPOOL })).equal(ADDR_14XB);
        expect.text(Json.scriptSummary({ key = #scripthash "989cdbfec177ff64a01148755a8f5fa0c9c21ca23d90dae2f190ff5a79a2be94"; chainStats = STATS_14XB; mempoolStats = NO_MEMPOOL })).equal(SH_14XB);
        let spent : Types.ScriptStats = { fundedTxoCount = 5_322; fundedTxoSum = 23_643_446_701; spentTxoCount = 5_321; spentTxoSum = 23_643_445_519; txCount = ?5_448 };
        expect.text(Json.scriptSummary({ key = #address "1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN2"; chainStats = spent; mempoolStats = NO_MEMPOOL })).equal(ADDR_1BVB);
      },
    );

    test(
      "the key is written as given (electrs echoes an upper-case scripthash)",
      func() {
        let zero : Types.ScriptStats = NO_MEMPOOL;
        expect.text(Json.scriptSummary({ key = #scripthash "ABCDEF0000000000000000000000000000000000000000000000000000000000"; chainStats = zero; mempoolStats = zero })).equal(SH_UPPER_UNKNOWN);
      },
    );

    test(
      "an unknown tx_count is null; the rest as blockstream.info's",
      func() {
        let out = Json.scriptSummary({ key = #address "14xb2HATmkBzrHf4CR2hZczEtjYpTh92d2"; chainStats = { STATS_14XB with txCount = null }; mempoolStats = NO_MEMPOOL });
        expect.text(out).equal(ADDR_14XB.replace(#text "\"spent_txo_sum\":0,\"tx_count\":6}", "\"spent_txo_sum\":0,\"tx_count\":null}"));
      },
    );

    test(
      "UTXO lists are blockstream.info's, in the order given; none is []",
      func() {
        let us : [Types.Utxo] = [
          { txid = internal("21d2eb195736af2a40d42107e6abd59c97eb6cffd4a5a7a7709e86590ae61987"); vout = 0; status = confirmedAt(100_002); value = 5_000_000 },
          { txid = internal("71b3dbaca67e9f9189dad3617138c19725ab541ef0b49c05a94913e9f28e3f4e"); vout = 0; status = confirmedAt(100_002); value = 5_000_000 },
          { txid = internal("74d681e0e03bafa802c8aa084379aa98d9fcd632ddc2ed9782b586ec87451f20"); vout = 1; status = confirmedAt(100_002); value = 5_000_000 },
          { txid = internal("b1ec9c44009147f3cee26caba45abec2610c74df9751fad14074119b5314da21"); vout = 0; status = confirmedAt(100_003); value = 5_000_000 },
          { txid = internal("971af80218684017722429be08548d1f30a2f1f220abc064380cbca5cabf7623"); vout = 1; status = confirmedAt(100_003); value = 5_000_000 },
          { txid = internal("563ea83f9641d37a36f9294d172fdb4fb86c19b0e9cac45e0b27610331138775"); vout = 0; status = confirmedAt(100_003); value = 5_000_000 },
        ];
        expect.text(Json.utxos(us.values())).equal(UTXOS_14XB);
        expect.text(Json.utxos([us[0]].values())).equal("[" # Json.utxo(us[0]) # "]");
        expect.text(Json.utxos(Iter.empty<Types.Utxo>())).equal("[]");
      },
    );
  },
);

suite(
  "Json: outspends",
  func() {
    test(
      "outspends are blockstream.info's: unspent, and spent with the spender",
      func() {
        let spender : Types.Spender = { txid = internal("74d681e0e03bafa802c8aa084379aa98d9fcd632ddc2ed9782b586ec87451f20"); vin = 0; status = confirmedAt(100_002) };
        expect.text(Json.outspends([#unspent, #spent(?spender)].values())).equal(OUTSPENDS_71B3);
        expect.text(Json.outspend(#unspent)).equal("{\"spent\":false}");
        expect.text(Json.outspends(Iter.empty<Types.Outspend>())).equal("[]");
      },
    );

    test(
      "spent by an unknown transaction: {\"spent\":true} alone",
      func() {
        expect.text(Json.outspend(#spent null)).equal("{\"spent\":true}");
        expect.text(Json.outspends([#unspent, #spent null].values())).equal("[{\"spent\":false},{\"spent\":true}]");
      },
    );
  },
);
