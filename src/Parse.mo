// How Esplora reads the hashes, numbers, scripthashes and addresses in a
// route's path. A null (or `#invalid`) means a malformed parameter, which
// Esplora answers with the matching `Errors.Error` (#invalidHex,
// #invalidNumber, #invalidScripthash, #invalidAddress), before it looks
// anything up.
//
// The reference is electrs (Blockstream/electrs, branch new-index,
// src/rest.rs) as blockstream.info serves it.

import Blob "mo:core/Blob";
import Nat "mo:core/Nat";
import Nat8 "mo:core/Nat8";
import Nat32 "mo:core/Nat32";
import Text "mo:core/Text";
import VarArray "mo:core/VarArray";
import Prim "mo:⛔";

import Address "mo:bitcoin-primitives/Address";

module {

  // The value of a hex digit (either case), or null.
  func nibble(c : Char) : ?Nat8 {
    let v = Prim.charToNat32(c);
    if (v >= 0x30 and v <= 0x39) return ?(v - 0x30).toNat().toNat8();
    if (v >= 0x61 and v <= 0x66) return ?(v - 0x57).toNat().toNat8();
    if (v >= 0x41 and v <= 0x46) return ?(v - 0x37).toNat().toNat8();
    null;
  };

  // A 32-byte hash (block hash or txid) from its 64-digit display hex,
  // either case, in internal byte order (the display is byte-reversed).
  // Null unless exactly 64 hex digits. Never traps.
  public func hash(t : Text) : ?Blob {
    if (t.size() != 64) return null;
    let out = VarArray.repeat<Nat8>(0, 32);
    var i = 0; // digit index; digit pair k is byte 31 - k
    for (c in t.chars()) {
      let n = switch (nibble(c)) { case (?n) n; case null return null };
      let k = 31 - i / 2 : Nat;
      if (i % 2 == 0) out[k] := n << 4 else out[k] := out[k] | n;
      i += 1;
    };
    ?out.toBlob();
  };

  // A Nat in decimal digits only (leading zeros allowed). Null if empty or
  // on any other character, a sign included.
  public func nat(t : Text) : ?Nat {
    if (t.size() == 0) return null;
    var n : Nat = 0;
    let zero = Prim.charToNat32('0');
    for (c in t.chars()) {
      let v32 = Prim.charToNat32(c);
      if (v32 < zero or v32 > zero + 9) return null;
      n := n * 10 + Nat32.toNat(v32 - zero);
    };
    ?n;
  };

  // A vout, electrs's u32: decimal digits, at most 2^32 - 1. Null
  // otherwise (`Errors.#invalidNumber`).
  public func vout(t : Text) : ?Nat {
    let ?n = nat(t) else return null;
    if (n > 0xffff_ffff) null else ?n;
  };

  // A scripthash: the SHA-256 of an output script as 64 hex digits, either
  // case, in the hash's own byte order (not reversed as a txid is, nor as
  // Electrum's scripthash is). Null unless exactly 64 hex digits
  // (`Errors.#invalidScripthash`, for any malformed one, as electrs).
  public func scripthash(t : Text) : ?Blob {
    if (t.size() != 64) return null;
    let out = VarArray.repeat<Nat8>(0, 32);
    var i = 0;
    for (c in t.chars()) {
      let n = switch (nibble(c)) { case (?n) n; case null return null };
      if (i % 2 == 0) out[i / 2] := n << 4 else out[i / 2] := out[i / 2] | n;
      i += 1;
    };
    ?out.toBlob();
  };

  public type AddressResult = {
    #script : Blob; // the output script it pays
    #otherNetwork; // an address of another network (`Errors.#addressOnInvalidNetwork`)
    #invalid; // not an address (`Errors.#invalidAddress`)
  };

  // An address on `network` (bitcoin-primitives' `Address.toScript`: Base58
  // P2PKH and P2SH, Bech32 and Bech32m witness programs, all lower or all
  // upper case), or one of mainnet, testnet (and signet) or regtest that
  // isn't `network`, which electrs refuses as on the wrong network.
  public func address(network : Address.Network, t : Text) : AddressResult {
    switch (Address.toScript(network, t)) {
      case (?s) return #script s;
      case null {};
    };
    for (n in [Address.MAINNET, Address.TESTNET, Address.REGTEST].values()) {
      if (n != network and Address.toScript(n, t) != null) return #otherNetwork;
    };
    #invalid;
  };

};
