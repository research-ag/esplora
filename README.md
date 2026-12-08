# esplora

Esplora's HTTP API formats for Motoko: what its routes answer, byte for
byte, with no opinion about where the data comes from. All modules are
pure: no state.

The reference is electrs ([Blockstream/electrs](https://github.com/Blockstream/electrs),
branch `new-index`, `src/rest.rs`) as blockstream.info serves it. The tests
compare with blockstream.info's answers for real blocks and transactions.

Plain Bitcoin codecs (headers, transactions, scripts, addresses, the
merkleblock) are in the `bitcoin-primitives` package
([research-ag/bitcoin-primitives](https://github.com/research-ag/bitcoin-primitives));
this one holds only what is Esplora's.

## Modules

### `Types`

Plain records for what Esplora returns: `Block` (`/block/:hash`,
`/blocks`, with mempool.space's fee fields as `BlockFees`), `BlockStatus`,
`Tx` (`/tx/:txid`, `/block/:hash/txs`: a transaction as
bitcoin-primitives' `Tx.parse` gives it, with its txid, the output each
input spends as a `TxOut`, its fee and status), `TxStatus`, `MerkleProof`, `ScriptStats` and `ScriptSummary`
(`/address/:address`, `/scripthash/:hash`), `Utxo` (`.../utxo`), and
`Outspend` with its `Spender` (`/tx/:txid/outspend/:vout`,
`/tx/:txid/outspends`). Fields are named after Esplora's, in
lowerCamelCase. Hashes are 32 bytes in internal byte order.

### `Json`

The writers, in electrs's field order and number formats: `block`,
`blocks`, `blockStatus`, `tx`, `txs`, `txStatus`, `merkleProof`, and
`difficulty` (from the compact target, 8 decimals). `tx` derives
each script's disassembly (bitcoin-primitives' `Script.asm`), each
output's and prevout's `scriptpubkey_type` (`ScriptType.of`) and address
(on the network given), each input's `is_coinbase`, and the inner scripts
of P2SH and P2WSH spends (`InnerScripts`); its tests are 20 coinbases
chosen to cover every output type and disassembly case a coinbase has
had, and 9 transactions that spend each kind of output (p2pk, p2pkh,
P2SH multisig, P2SH-P2WPKH, P2SH-P2WSH, v0_p2wpkh, v0_p2wsh, and v1_p2tr
by key and by script path). `txs` writes `/block/:hash/txs`'s array.
`txids` writes `["<txid>",...]` straight into one byte buffer of its
exact size, as a block can have over 10,000.

`scriptStats` and `scriptSummary` (keys in alphabetical order, as
electrs's `json!` maps have them), `utxo` and `utxos`, `outspend` and
`outspends`; `utxos` and `outspends` take an `Iter`, so a server can look
each item up as it is written. A `Block` with `fees` gets
`"extras":{"totalFees","medianFee","feeRange"}` after electrs's fields, as
mempool.space's `/api/v1/block/:hash` begins its `extras`; `feeRate`
writes a milli-sat/vB rate in sat/vB. The tests compare with
blockstream.info's answers for an address, its scripthash, its UTXOs and
a transaction's outspends, and mempool.space's for a block's fees.

### `Parse`, `Errors`

- `Parse.hash`: a 64-digit display hex hash (either case) to internal
  bytes; `Parse.nat`: decimal digits; `Parse.vout`: a u32, as electrs;
  `Parse.scripthash`: 64 hex digits in the hash's own order (not reversed).
  Null on anything else, never a trap. `Parse.address`: an address on a
  network to its output script (bitcoin-primitives' `Address.toScript`),
  `#otherNetwork` for an address of mainnet, testnet or regtest that
  isn't the one given, `#invalid` else.
- `Errors.Error`: electrs's answers to a malformed parameter ("Invalid hex
  string", "Invalid number", "Invalid scripthash", "base58 error",
  "Address on invalid network", 400) and to a lookup that finds nothing
  ("Block not found", "Transaction not found", ..., 404), with `status`
  and `text`.

### `InnerScripts`

- `of(scriptSig, witness, prevoutScript)`: electrs's `get_innerscripts`,
  the redeem script of a P2SH spend (its scriptSig's last push,
  bitcoin-primitives' `Script.lastPush`) and the witness script of a
  P2WSH or P2SH-P2WSH spend (its witness's last item), which `Json.tx`
  writes as `inner_redeemscript_asm` and `inner_witnessscript_asm`.

### `ScriptType`

- `of(script)`: Esplora's `scriptpubkey_type` ("empty", "op_return",
  "p2pk", "p2pkh", "p2sh", "v0_p2wpkh", "v0_p2wsh", "v1_p2tr", "unknown").

## Where this differs from blockstream.info

On purpose, for a server that doesn't have every block's data:

- A `Block` field that is null is left out: `tx_count`, `size` and
  `weight` before the server knows them, and `previousblockhash` for
  genesis (electrs writes `null`).
- `difficulty` has exactly 8 decimals, rounded down (`14484.16236122`
  where electrs writes the f64 `14484.162361225399`).
- For a server that keeps the unspent outputs and not the history:
  `ScriptStats.txCount` may be null (written `null`), and an `Outspend`
  may be spent without its spender (`{"spent":true}`).
- An address that doesn't parse is "base58 error", whatever the reason:
  electrs writes rust-bitcoin's error, which says "base58 error" for the
  strings tried (bad Base58 or Bech32, a bad checksum, mixed case, a wrong
  length) but has other texts for other failures.
- `extras` isn't electrs's: it is the start of mempool.space's, with fee
  rates of at most three decimals (mempool.space writes JavaScript
  numbers, `1.062124248496994`).

## Usage

The package is not on the mops registry. Depend on it by URL, pinned to a
commit, and list its dependencies too: mops does not install the
dependencies of a GitHub dependency. Replace `<commit>` with the full hash
of a commit on `main`; `git ls-remote https://github.com/research-ag/esplora
main` prints the latest. Pin bitcoin-primitives to the commit this
package's `mops.toml` pins (or a later one).

```toml
[dependencies]
core = "2.7.2"
esplora = "https://github.com/research-ag/esplora#main@<commit>"
bitcoin-primitives = "https://github.com/research-ag/bitcoin-primitives#script-last-push@a17ea0df2a9aa6d7653a8412b52623abcd439651"
sha2 = "0.4.0"
```

```motoko
import Errors "mo:esplora/Errors";
import Json "mo:esplora/Json";
import Parse "mo:esplora/Parse";

// GET /tx/:txid/status, with `statusOf : Blob -> Types.TxStatus` your own.
let (status, body) : (Nat16, Text) = switch (Parse.hash(segment)) {
  case (?txid) (200, Json.txStatus(statusOf(txid)));
  case null (Errors.status(#invalidHex), Errors.text(#invalidHex));
};
```
