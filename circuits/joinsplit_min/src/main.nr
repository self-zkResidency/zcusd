use std::hash::poseidon2_permutation as poseidon;

// Compile-time constants (no 'comptime' keyword in the type)
pub global MERKLE_DEPTH: u32 = 8;

fn hash2(a: Field, b: Field) -> Field {
    poseidon([a, b, 0, 0], 4)[0]
}

fn hash4(a: Field, b: Field, c: Field, d: Field) -> Field {
    poseidon([a, b, c, d], 4)[0]
}

// Merkle recompute (binary)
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

// Commitments and nullifiers
fn commit_note(asset_id: Field, value: Field, vk: Field, salt: Field) -> Field {
    hash4(asset_id, value, vk, salt)
}

fn derive_nullifier(owner_sk: Field, salt: Field, scope: Field, asset_id: Field) -> Field {
    hash4(owner_sk, salt, scope, asset_id)
}

// --------- I/O types ---------
struct InNoteOpen {
    commitment: Field,               // on-chain leaf
    value: u64,                      // private amount
    vk: Field,                       // viewer/receiver key
    salt: Field,                     // note blinding
    owner_sk: Field,                 // owner secret
    path: [Field; MERKLE_DEPTH],     // Merkle path
    index: u32,                      // leaf index
}

struct OutNote {
    value: u64,
    vk: Field,
    salt: Field,
}

// --------- Main circuit ---------
fn main(
    // Publics (ABI order - keep stable)
    root:             pub Field,
    asset_id:         pub Field,
    nullifier_0:      pub Field,
    nullifier_1:      pub Field,
    out_commitment_0: pub Field,
    out_commitment_1: pub Field,
    scope:            pub Field,

    // Privates
    in0: InNoteOpen,
    in1: InNoteOpen,
    out0: OutNote,
    out1: OutNote,
    fee: u64
) {
    // 1) Merkle membership for both inputs
    let r0 = compute_root(in0.commitment, in0.index, in0.path);
    let r1 = compute_root(in1.commitment, in1.index, in1.path);
    assert(r0 == root);
    assert(r1 == root);

    // 2) Nullifiers
    let nf0 = derive_nullifier(in0.owner_sk, in0.salt, scope, asset_id);
    let nf1 = derive_nullifier(in1.owner_sk, in1.salt, scope, asset_id);
    assert(nf0 == nullifier_0);
    assert(nf1 == nullifier_1);

    // 3) Output commitments
    let oc0 = commit_note(asset_id, out0.value as Field, out0.vk, out0.salt);
    let oc1 = commit_note(asset_id, out1.value as Field, out1.vk, out1.salt);
    assert(oc0 == out_commitment_0);
    assert(oc1 == out_commitment_1);

    // 4) Conservation (u64)
    let ins  = in0.value + in1.value;
    let outs = out0.value + out1.value;
    assert(ins == outs + fee);
}

#[test]
fn happy_joinsplit_min() {
    // --- public context ---
    let asset   = 5 as Field;
    let scope   = 9 as Field;
    
    std::println("=== CALCULANDO VALORES ===");

    // --- input notes (2) ---
    let in0_val: u64 = 7;
    let in1_val: u64 = 5;

    let vk0 = 11 as Field;
    let vk1 = 12 as Field;
    let s0  = 3 as Field;
    let s1  = 4 as Field;

    let C0 = commit_note(asset, in0_val as Field, vk0, s0);
    let C1 = commit_note(asset, in1_val as Field, vk1, s1);
    
    std::println("C0 (in0.commitment):");
    std::println(C0);
    std::println("C1 (in1.commitment):");
    std::println(C1);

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

    let OC0 = commit_note(asset, out0_val as Field, out0_vk, out0_s);
    let OC1 = commit_note(asset, out1_val as Field, out1_vk, out1_s);
    
    std::println("OC0 (out_commitment_0):");
    std::println(OC0);
    std::println("OC1 (out_commitment_1):");
    std::println(OC1);
    std::println("nf0 (nullifier_0):");
    std::println(nf0);
    std::println("nf1 (nullifier_1):");
    std::println(nf1);
    std::println("root:");
    std::println(root);

    main(
        // publics
        root, asset, nf0, nf1, OC0, OC1, scope,
        // privs: in0
        InNoteOpen {
            commitment: C0, value: in0_val, vk: vk0, salt: s0,
            owner_sk: sk0, path: p0, index: 0u32
        },
        // privs: in1
        InNoteOpen {
            commitment: C1, value: in1_val, vk: vk1, salt: s1,
            owner_sk: sk1, path: p1, index: 1u32
        },
        // privs: out0/out1 + fee
        OutNote { value: out0_val, vk: out0_vk, salt: out0_s },
        OutNote { value: out1_val, vk: out1_vk, salt: out1_s },
        fee
    );
}
