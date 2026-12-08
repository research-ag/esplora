// What Esplora's routes return, as plain records: a block
// (`/block/:hash`, `/blocks`), a block's status (`/block/:hash/status`), a
// transaction (`/tx/:txid`, `/block/:hash/txs`), its status
// (`/tx/:txid/status`), a Merkle proof (`/tx/:txid/merkle-proof`), an
// address's or a script's stats (`/address/:address`,
// `/scripthash/:hash`) and unspent outputs (`.../utxo`), and whether an
// output is spent (`/tx/:txid/outspend/:vout`, `/tx/:txid/outspends`).
// `Json` writes them in Esplora's form.
//
// The reference is electrs (Blockstream/electrs, branch new-index,
// src/rest.rs) as blockstream.info serves it. Fields are named after
// Esplora's, in lowerCamelCase.
//
// All hashes are 32 bytes in Bitcoin's internal byte order; the writers
// turn them into display hex.

import BitcoinTx "mo:bitcoin-primitives/Tx";

module {

  // `/block/:hash`, electrs's BlockValue, in its field order. `difficulty`
  // isn't a field: the writer derives it from `bits`.
  //
  // Where this differs from blockstream.info: electrs always writes
  // `tx_count`, `size` and `weight`, and writes `"previousblockhash":null`
  // for genesis. Here a null leaves the field out: a server that doesn't
  // know a block's body or size yet says nothing rather than a wrong
  // number, and genesis has no `previousblockhash`.
  //
  // `fees`, when known, is written after electrs's fields as
  // mempool.space's `extras` (see `BlockFees`); electrs has no such field.
  public type Block = {
    id : Blob; // the block hash
    height : Nat;
    version : Nat32;
    timestamp : Nat32;
    txCount : ?Nat;
    size : ?Nat;
    weight : ?Nat;
    merkleRoot : Blob;
    previousBlockHash : ?Blob;
    mediantime : Nat32;
    nonce : Nat32;
    bits : Nat32;
    fees : ?BlockFees;
  };

  // A block's fees, as mempool.space's `extras` has them
  // (`/api/v1/block/:hash`): `totalFees`, the sum of its transactions'
  // fees in satoshis, and `feeRange`, the fee rates of its transactions
  // other than the coinbase: the minimum, the 10th, 25th, 50th, 75th and
  // 90th percentiles and the maximum, seven values, in milli-sat/vB.
  // `medianFee` is the 50th percentile. mempool.space writes the rates
  // in sat/vB as JavaScript numbers; `Json.block` writes them in sat/vB
  // with up to three decimals, exactly.
  public type BlockFees = {
    totalFees : Nat;
    feeRange : [Nat];
  };

  // `/block/:hash/status`, electrs's BlockStatus. For a block of the best
  // chain: its height, and `nextBest`, the next block of the best chain
  // (null for the tip). electrs answers any other hash, a fork block or an
  // unknown one, with `inBestChain = false` and both null.
  public type BlockStatus = {
    inBestChain : Bool;
    height : ?Nat;
    nextBest : ?Blob;
  };

  // `/tx/:txid/status`, electrs's TransactionStatus: confirmed with the
  // block's height, hash and time, or not.
  public type TxStatus = {
    #unconfirmed;
    #confirmed : { blockHeight : Nat; blockHash : Blob; blockTime : Nat32 };
  };

  // `/tx/:txid` and an item of `/block/:hash/txs`, electrs's
  // TransactionValue: the transaction as bitcoin-primitives parses it
  // (`Tx.parse`), its txid, the output each input spends, its fee and its
  // status. `Json.tx` derives the rest: each script's disassembly, an
  // output's `scriptpubkey_type` and address, whether an input is a
  // coinbase's, and the inner scripts of P2SH and P2WSH spends
  // (`InnerScripts`).
  //
  // `prevouts[i]` is input i's spent output, written as its `prevout`;
  // null (or past the array's end) writes `"prevout":null`, as electrs
  // does for a coinbase's input, which spends nothing. electrs knows every
  // other input's. `fee` is what the inputs pay over the outputs, 0 for a
  // coinbase: the caller sums it, as electrs does from the prevouts.
  public type Tx = {
    txid : Blob;
    tx : BitcoinTx.Tx;
    prevouts : [?TxOut];
    fee : Nat;
    status : TxStatus;
  };

  // An output, electrs's TxOutValue: `/tx/:txid`'s outputs and each
  // input's `prevout`. Its value in satoshis and its script.
  public type TxOut = {
    value : Nat;
    script : Blob;
  };

  // `/tx/:txid/merkle-proof`, Electrum's `blockchain.transaction.get_merkle`:
  // the sibling of each ancestor of the leaf at `pos`, lowest first (empty
  // for a block of one transaction).
  public type MerkleProof = {
    blockHeight : Nat;
    merkle : [Blob];
    pos : Nat;
  };

  // `chain_stats` and `mempool_stats` of `/address/:address` and
  // `/scripthash/:hash`, electrs's ScriptStats: the outputs a script was
  // paid (`funded`) and the ones it spent, counted and summed in
  // satoshis, and the transactions that did either.
  //
  // Where this differs from blockstream.info: a null `txCount` is written
  // as `null` (electrs always has the number). A server that keeps the
  // unspent outputs only, without the history, knows no transaction
  // count; it can still answer with funded = its unspent outputs and
  // spent = 0, so that funded - spent is the balance and the unspent
  // count, as for electrs.
  public type ScriptStats = {
    fundedTxoCount : Nat;
    fundedTxoSum : Nat;
    spentTxoCount : Nat;
    spentTxoSum : Nat;
    txCount : ?Nat;
  };

  // `/address/:address` or `/scripthash/:hash`: what was asked for, as
  // the path had it (electrs echoes the path's text, in its case), and
  // the script's stats in the chain and in the mempool.
  public type ScriptSummary = {
    key : { #address : Text; #scripthash : Text };
    chainStats : ScriptStats;
    mempoolStats : ScriptStats;
  };

  // An item of `/address/:address/utxo` and `/scripthash/:hash/utxo`,
  // electrs's UtxoValue: an unspent output, its transaction's status and
  // its value in satoshis.
  public type Utxo = {
    txid : Blob;
    vout : Nat;
    status : TxStatus;
    value : Nat;
  };

  // `/tx/:txid/outspend/:vout` and an item of `/tx/:txid/outspends`,
  // electrs's SpendingValue: unspent, or spent by input `vin` of
  // transaction `txid`, with its status.
  //
  // Where this differs from blockstream.info: `#spent null`, spent by a
  // transaction the server doesn't know, is written `{"spent":true}`.
  // electrs always knows the spender. A server that keeps the unspent
  // outputs only knows that an output is gone from the set.
  public type Outspend = {
    #unspent;
    #spent : ?Spender;
  };

  public type Spender = {
    txid : Blob;
    vin : Nat;
    status : TxStatus;
  };

};
