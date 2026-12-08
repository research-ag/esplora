// Tests for Parse (hashes and numbers in a path) and Errors (the answers
// to what doesn't parse or isn't found).

import { test; suite; expect } "mo:test";
import Text "mo:core/Text";

import Address "mo:bitcoin-primitives/Address";
import Header "mo:bitcoin-primitives/Header";

import Errors "../src/Errors";
import Parse "../src/Parse";

let HASH = "0000000000013b8ab2cd513b0261a14096412195a72a0c4827d229dcc7e0f7af";
let Z62 = "00000000000000000000000000000000000000000000000000000000000000";
let Z63 = Z62 # "0";

suite(
  "Parse.hash",
  func() {
    test(
      "64 hex digits, either case, to internal byte order",
      func() {
        let want = ?Header.reverse32(Header.hexToBlob(HASH));
        assert Parse.hash(HASH) == want;
        assert Parse.hash(HASH.toUpper()) == want;
        // Byte order: the first display byte is the last internal one.
        switch (Parse.hash("01" # Z62)) {
          case (?h) assert h.size() == 32 and h[31] == 0x01 and h[0] == 0x00;
          case null assert false;
        };
        assert Parse.hash("abcdefABCDEF0123456789abcdefABCDEF0123456789abcdefABCDEF01234567") != null;
      },
    );

    test(
      "anything else is null, never a trap",
      func() {
        for (
          t in [
            "",
            "zz",
            "abc",
            Z63,
            HASH # "0",
            "zz" # Z62,
            "0x" # Z62,
            " " # Z63,
            Z63 # " ",
            "g" # Z63,
            "é" # Z63,
          ].values()
        ) {
          expect.bool(Parse.hash(t) == null).isTrue();
        };
      },
    );
  },
);

suite(
  "Parse.nat",
  func() {
    test(
      "decimal digits only",
      func() {
        assert Parse.nat("0") == ?0;
        assert Parse.nat("100002") == ?100_002;
        assert Parse.nat("007") == ?7;
        assert Parse.nat("340282366920938463463374607431768211456") == ?340_282_366_920_938_463_463_374_607_431_768_211_456;
        for (t in ["", "x", "-1", "+1", "1.0", " 1", "1 ", "0x10", "١"].values()) {
          expect.bool(Parse.nat(t) == null).isTrue();
        };
      },
    );
  },
);

suite(
  "Parse.vout",
  func() {
    test(
      "electrs's u32: decimal digits up to 2^32 - 1",
      func() {
        assert Parse.vout("0") == ?0;
        assert Parse.vout("1") == ?1;
        assert Parse.vout("4294967295") == ?4_294_967_295;
        // blockstream.info, 2026-12-08: "Invalid number" for each.
        for (t in ["4294967296", "x", "-1", "", "1.5"].values()) {
          expect.bool(Parse.vout(t) == null).isTrue();
        };
      },
    );
  },
);

suite(
  "Parse.scripthash",
  func() {
    test(
      "64 hex digits, either case, in the hash's own byte order",
      func() {
        let sh = "989cdbfec177ff64a01148755a8f5fa0c9c21ca23d90dae2f190ff5a79a2be94";
        let want = ?Header.hexToBlob(sh);
        assert Parse.scripthash(sh) == want;
        assert Parse.scripthash(sh.toUpper()) == want;
        switch (Parse.scripthash("01" # Z62)) {
          case (?h) assert h.size() == 32 and h[0] == 0x01 and h[31] == 0x00;
          case null assert false;
        };
      },
    );

    test(
      "anything else is null (electrs: \"Invalid scripthash\", for bad hex too)",
      func() {
        // blockstream.info, 2026-12-08: zz, abcd, 62 and 65 digits, a "G".
        for (t in ["", "zz", "abcd", Z62, Z63, Z63 # "00", "G" # Z63, " " # Z63].values()) {
          expect.bool(Parse.scripthash(t) == null).isTrue();
        };
      },
    );
  },
);

suite(
  "Parse.address",
  func() {
    func script(t : Text) : Blob = switch (Parse.address(Address.MAINNET, t)) {
      case (#script s) s;
      case (#otherNetwork) { assert false; "" };
      case (#invalid) { assert false; "" };
    };

    test(
      "mainnet addresses to their scripts, Bech32 in either case but not mixed",
      func() {
        // The script of 14xb2HATmkBzrHf4CR2hZczEtjYpTh92d2, whose SHA-256 is
        // the scripthash blockstream.info answers for it.
        expect.blob(script("14xb2HATmkBzrHf4CR2hZczEtjYpTh92d2")).equal(Header.hexToBlob("76a9142b6ba7c9d796b75eef7942fc9288edd37c32f5c388ac"));
        expect.blob(script("bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t4")).equal(Header.hexToBlob("0014751e76e8199196d454941c45d1b3a323f1433bd6"));
        expect.blob(script("BC1QW508D6QEJXTDG4Y5R3ZARVARY0C5XW7KV8F3T4")).equal(Header.hexToBlob("0014751e76e8199196d454941c45d1b3a323f1433bd6"));
        expect.blob(script("3J98t1WpEZ73CNmQviecrnyiWrnqRhWNLy")).equal(Header.hexToBlob("a914b472a266d0bd89c13706a4132ccfb16f7c3b9fcb87"));
        // Witness versions 1 and 2 (blockstream.info answers both).
        assert script("bc1p0xlxvlhemja6c4dqv22uapctqupfhlxm9h8z3k2e72q4k9hcz7vqzk5jj0").size() == 34;
        expect.blob(script("bc1zw508d6qejxtdg4y5r3zarvaryvaxxpcs")).equal(Header.hexToBlob("5210751e76e8199196d454941c45d1b3a323"));
      },
    );

    test(
      "testnet, signet and regtest addresses are on another network",
      func() {
        // blockstream.info, 2026-12-08: "Address on invalid network".
        for (t in ["tb1qw508d6qejxtdg4y5r3zarvary0c5xw7kxpjzsx", "mipcBbFg9gMiCh81Kj8tqqdgoZub1ZJRfn", "2NBFNJTktNa7GZusGbDbGKRZTxdK9VVez3n", "bcrt1qw508d6qejxtdg4y5r3zarvary0c5xw7kygt080"].values()) {
          expect.bool(Parse.address(Address.MAINNET, t) == #otherNetwork).isTrue();
        };
        // And the other way round.
        expect.bool(Parse.address(Address.TESTNET, "14xb2HATmkBzrHf4CR2hZczEtjYpTh92d2") == #otherNetwork).isTrue();
      },
    );

    test(
      "anything else is invalid",
      func() {
        // blockstream.info, 2026-12-08: "base58 error" for each.
        for (t in ["notanaddress", "1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN3", "1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN", "bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t5", "bc1QW508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t4", ""].values()) {
          expect.bool(Parse.address(Address.MAINNET, t) == #invalid).isTrue();
        };
      },
    );
  },
);

suite(
  "Errors",
  func() {
    test(
      "electrs's status codes and texts",
      func() {
        let cases : [(Errors.Error, Nat16, Text)] = [
          (#invalidHex, 400, "Invalid hex string"),
          (#invalidNumber, 400, "Invalid number"),
          (#invalidScripthash, 400, "Invalid scripthash"),
          (#invalidAddress, 400, "base58 error"),
          (#addressOnInvalidNetwork, 400, "Address on invalid network"),
          (#blockNotFound, 404, "Block not found"),
          (#txNotFound, 404, "Transaction not found"),
          (#txNotFoundOrUnconfirmed, 404, "Transaction not found or is unconfirmed"),
          (#txIndexOutOfRange, 404, "tx index out of range"),
        ];
        for ((e, status, text) in cases.values()) {
          assert Errors.status(e) == status;
          expect.text(Errors.text(e)).equal(text);
        };
      },
    );
  },
);
