// Tests for InnerScripts: electrs's get_innerscripts, case by case. The
// fixtures' spends (test/Json.test.mo) check it against blockstream.info.

import { test; suite } "mo:test";
import Array "mo:core/Array";
import Nat8 "mo:core/Nat8";

import Header "mo:bitcoin-primitives/Header";
import Script "mo:bitcoin-primitives/Script";

import InnerScripts "../src/InnerScripts";

func unhex(t : Text) : Blob = Header.hexToBlob(t);

let H20 = "751e76e8199196d454941c45d1b3a323f1433bd6";
let H32 = "1863143c14c5166804bd19203356da136c985678cd4d27a1b8c6329604903262";

let P2SH = Script.p2sh(unhex(H20));
let P2WSH = Script.witness(0, unhex(H32));
let P2WPKH = Script.witness(0, unhex(H20));
let P2TR = Script.witness(1, unhex(H32));
let P2PKH = Script.p2pkh(unhex(H20));

func cat(a : Blob, b : Blob) : Blob = Array.tabulate<Nat8>(a.size() + b.size(), func(i) = if (i < a.size()) a[i] else b[i - a.size() : Nat]).toBlob();

suite(
  "InnerScripts.of",
  func() {
    test(
      "P2SH: the scriptSig's last push is the redeem script",
      func() {
        let redeem = unhex("5121" # "02" # H32 # "51ae"); // 1-of-1 multisig
        let scriptSig = cat(unhex("00" # "01aa" # "25"), redeem);
        let i = InnerScripts.of(scriptSig, [], P2SH);
        assert i.redeemScript == ?redeem and i.witnessScript == null;
      },
    );

    test(
      "P2SH-P2WPKH: a redeem script, no witness script",
      func() {
        let i = InnerScripts.of(cat(unhex("16"), P2WPKH), [unhex("3044"), unhex("02" # H32)], P2SH);
        assert i.redeemScript == ?P2WPKH and i.witnessScript == null;
      },
    );

    test(
      "P2SH-P2WSH and P2WSH: the witness's last item is the witness script",
      func() {
        let ws = unhex("51");
        let i = InnerScripts.of(cat(unhex("22"), P2WSH), [unhex("aa"), ws], P2SH);
        assert i.redeemScript == ?P2WSH and i.witnessScript == ?ws;
        let j = InnerScripts.of("", [unhex("aa"), ws], P2WSH);
        assert j.redeemScript == null and j.witnessScript == ?ws;
        // A P2WSH spend without a witness has none.
        assert InnerScripts.of("", [], P2WSH).witnessScript == null;
      },
    );

    test(
      "none: P2SH whose scriptSig ends in an opcode or doesn't parse; taproot; others",
      func() {
        assert InnerScripts.of(unhex("0101" # "51"), [], P2SH).redeemScript == null;
        assert InnerScripts.of(unhex("02aa"), [], P2SH).redeemScript == null;
        assert InnerScripts.of("", [], P2SH).redeemScript == null;
        // A taproot script path: no inner script, whatever the witness.
        let t = InnerScripts.of("", [unhex("aa"), unhex("51"), unhex("c0" # H32)], P2TR);
        assert t.redeemScript == null and t.witnessScript == null;
        // The scriptSig and witness of other outputs are not looked at.
        let p = InnerScripts.of(cat(unhex("16"), P2WSH), [unhex("51")], P2PKH);
        assert p.redeemScript == null and p.witnessScript == null;
        let w = InnerScripts.of("", [unhex("3044"), unhex("02" # H32)], P2WPKH);
        assert w.redeemScript == null and w.witnessScript == null;
      },
    );
  },
);
