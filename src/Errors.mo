// Esplora's error answers: the status code and the plain-text body.
//
// The reference is electrs (Blockstream/electrs, branch new-index,
// src/rest.rs) as blockstream.info serves it. A malformed hash or number
// is a 400 with the text of the parse error's conversion into an
// HttpError; a lookup that finds nothing is a 404 with the route's own
// text. electrs parses every parameter of a route before it looks
// anything up, so a route with a malformed parameter is a 400 even if the
// block or transaction doesn't exist.

module {

  public type Error = {
    #invalidHex; // 400: a hash isn't 64 hex digits
    #invalidNumber; // 400: a number isn't decimal digits (a vout: or over 2^32 - 1)
    #invalidScripthash; // 400: a scripthash isn't 64 hex digits
    #invalidAddress; // 400: an address that doesn't parse (see `text`)
    #addressOnInvalidNetwork; // 400: an address of another network
    #blockNotFound; // 404: no block with that hash or at that height
    #txNotFound; // 404: `/tx/:txid/hex`, `/raw`, `/outspends` for an unknown txid
    #txNotFoundOrUnconfirmed; // 404: the Merkle proofs of an unknown or unconfirmed txid
    #txIndexOutOfRange; // 404: `/block/:hash/txid/:index` past the last
  };

  public func status(e : Error) : Nat16 = switch (e) {
    case (#invalidHex or #invalidNumber or #invalidScripthash or #invalidAddress or #addressOnInvalidNetwork) 400;
    case (#blockNotFound or #txNotFound or #txNotFoundOrUnconfirmed or #txIndexOutOfRange) 404;
  };

  // An address that doesn't parse: electrs answers with rust-bitcoin's
  // parse error, whose text depends on how the string fails. For the
  // strings tried on blockstream.info (2026-12-08: bad Base58 and Bech32,
  // a bad checksum, mixed case, a wrong length) it was "base58 error",
  // which is the text here for all of them.
  public func text(e : Error) : Text = switch (e) {
    case (#invalidHex) "Invalid hex string";
    case (#invalidNumber) "Invalid number";
    case (#invalidScripthash) "Invalid scripthash";
    case (#invalidAddress) "base58 error";
    case (#addressOnInvalidNetwork) "Address on invalid network";
    case (#blockNotFound) "Block not found";
    case (#txNotFound) "Transaction not found";
    case (#txNotFoundOrUnconfirmed) "Transaction not found or is unconfirmed";
    case (#txIndexOutOfRange) "tx index out of range";
  };

};
