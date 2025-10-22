// Happy-path test for minimal JoinSplit using std::hash::poseidon2_permutation.
// Re-declares tiny helpers (same as circuit) to create commitments, nullifiers, and a toy Merkle root.

use std::hash::poseidon2_permutation as poseidon;

global T: comptime u32 = 4;
pub global MERKLE_DEPTH: comptime u32 = 8;

// --- local helpers (mirror circuit) ---
fn hash2(a: Field, b: Field) -> Field {
    let r = poseidon([a, b, 0, 0], T)[0];
    println!("hash2: {}", r);
    r
}

fn hash4(a: Field, b: Field, c: Field, d: Field) -> Field {
    let r = poseidon([a, b, c, d], T)[0];
    println!("hash4: {}", r);
    r
}

fn commit_note(asset_id: Field, value: Field, vk: Field, salt: Field) -> Field {
    hash4(asset_id, value, vk, salt)
}

fn derive_nullifier(owner_sk: Field, salt: Field, scope: Field, asset_id: Field) -> Field {
    hash4(owner_sk, salt, scope, asset_id)
}

// Merkle recompute (binary) - same as in main circuit
fn compute_root(mut leaf: Field, mut index: u32, path: [Field; MERKLE_DEPTH]) -> Field {
    for i in 0..MERKLE_DEPTH {
        let sib = path[i];
        let left  = if (index & 1u32) == 0u32 { leaf } else { sib };
        let right = if (index & 1u32) == 0u32 { sib } else { leaf };
        leaf = hash2(left, right);
        index = index >> 1u32;
    }
    leaf
}

#[test]
fn happy_joinsplit_min() {
    // --- public context ---
    let asset   = 5 as Field;
    let scope   = 9 as Field;

    // --- input notes (2) ---
    let in0_val: u64 = 7;
    let in1_val: u64 = 5;

    let vk0 = 11 as Field;
    let vk1 = 12 as Field;
    let s0  = 3 as Field;
    let s1  = 4 as Field;

    let C0 = commit_note(asset, in0_val as Field, vk0, s0);
    let C1 = commit_note(asset, in1_val, vk1, s1);

    // Build paths (only level-0 sibling is set)
    let mut p0: [Field; MERKLE_DEPTH] = [0; MERKLE_DEPTH];
    let mut p1: [Field; MERKLE_DEPTH] = [0; MERKLE_DEPTH];
    p0[0] = C1;
    p1[0] = C0;

    // Calculate root using compute_root (should be same for both leaves)
    let root = compute_root(C0, 0u32, p0);

    // Nullifiers (owner secrets)
    let sk0 = 21 as Field;
    let sk1 = 22 as Field;
    let nf0 = derive_nullifier(sk0, s0, scope, asset);
    let nf1 = derive_nullifier(sk1, s1, scope, asset);

    // --- outputs ---
    let out0_val: u64 = 8;
    let out1_val: u64 = 3;
    let fee: u64 = 1; // 7 + 5 = 12 = 8 + 3 + 1

    let out0_vk = 13 as Field;
    let out1_vk = 14 as Field;
    let out0_s  = 8 as Field;
    let out1_s  = 9 as Field;

    let OC0 = commit_note(asset, out0_val, out0_vk, out0_s);
    let OC1 = commit_note(asset, out1_val, out1_vk, out1_s);

    super::main(
        // publics
        root, asset, nf0, nf1, OC0, OC1, scope,
        // privs: in0
        super::InNoteOpen {
            commitment: C0, value: in0_val, vk: vk0, salt: s0,
            owner_sk: sk0, path: p0, index: 0u32
        },
        // privs: in1
        super::InNoteOpen {
            commitment: C1, value: in1_val, vk: vk1, salt: s1,
            owner_sk: sk1, path: p1, index: 1u32
        },
        // privs: out0/out1 + fee
        super::OutNote { value: out0_val, vk: out0_vk, salt: out0_s },
        super::OutNote { value: out1_val, vk: out1_vk, salt: out1_s },
        fee
    );
}

// Negative sanity: conservation must hold.
// Uncomment this to see a failing test.
// #[test]
// fn fails_on_bad_conservation() {
//     let asset = 5 as Field;
//     let scope = 9 as Field;
//     let in0_val: u64 = 7;
//     let in1_val: u64 = 5;
//     let vk0 = 11 as Field; let s0 = 3 as Field;
//     let vk1 = 12 as Field; let s1 = 4 as Field;
//     let C0 = commit_note(asset, in0_val, vk0, s0);
//     let C1 = commit_note(asset, in1_val, vk1, s1);
//     let root = hash2(C0, C1);
//     let mut p0: [Field; MERKLE_DEPTH] = [0; MERKLE_DEPTH];
//     let mut p1: [Field; MERKLE_DEPTH] = [0; MERKLE_DEPTH];
//     p0[0] = C1; p1[0] = C0;
//     let sk0 = 21 as Field; let sk1 = 22 as Field;
//     let nf0 = derive_nullifier(sk0, s0, scope, asset);
//     let nf1 = derive_nullifier(sk1, s1, scope, asset);
//     let out0_val: u64 = 8; let out1_val: u64 = 4; // <-- breaks conservation (8+4 != 7+5-1)
//     let fee: u64 = 1;
//     let OC0 = commit_note(asset, out0_val, 13 as Field, 8 as Field);
//     let OC1 = commit_note(asset, out1_val, 14 as Field, 9 as Field);
//     super::main(
//         root, asset, nf0, nf1, OC0, OC1, scope,
//         super::InNoteOpen { commitment: C0, value: in0_val, vk: vk0, salt: s0, owner_sk: sk0, path: p0, index: 0u32 },
//         super::InNoteOpen { commitment: C1, value: in1_val, vk: vk1, salt: s1, owner_sk: sk1, path: p1, index: 1u32 },
//         super::OutNote { value: out0_val, vk: 13 as Field, salt: 8 as Field },
//         super::OutNote { value: out1_val, vk: 14 as Field, salt: 9 as Field },
//         fee
//     );
// }
