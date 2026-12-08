// The scripts inside a P2SH or P2WSH spend, which Esplora shows with an
// input as `inner_redeemscript_asm` and `inner_witnessscript_asm`.
//
// The reference is electrs's `get_innerscripts` (Blockstream/electrs,
// branch new-index, src/util/script.rs), from the input and the output it
// spends:
//   - the redeem script, for a P2SH output: the scriptSig's last
//     instruction, if it is a push (rust-bitcoin's `instructions().last()`,
//     bitcoin-primitives' `Script.lastPush`);
//   - the witness script, for a P2WSH output or a P2SH output whose redeem
//     script is P2WSH (P2SH-P2WSH): the witness's last item, if it has one.
// Nothing else: a taproot script-path spend shows no inner script, and
// neither does P2SH-P2WPKH's witness.

import Script "mo:bitcoin-primitives/Script";

module {

  public type Inner = {
    redeemScript : ?Blob;
    witnessScript : ?Blob;
  };

  // The inner scripts of an input with `scriptSig` and `witness` (its
  // stack's items, empty for none) that spends an output with
  // `prevoutScript`.
  public func of(scriptSig : Blob, witness : [Blob], prevoutScript : Blob) : Inner {
    let redeemScript = if (Script.isP2sh(prevoutScript)) Script.lastPush(scriptSig) else null;
    let wrapsP2wsh = switch redeemScript {
      case (?r) Script.isP2wsh(r);
      case null false;
    };
    let witnessScript = if ((Script.isP2wsh(prevoutScript) or wrapsP2wsh) and witness.size() > 0) ?witness[witness.size() - 1 : Nat] else null;
    { redeemScript; witnessScript };
  };

};
