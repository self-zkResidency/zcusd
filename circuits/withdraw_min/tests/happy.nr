// Happy-path test for minimal Withdraw using std::hash::poseidon2_permutation.

use std::hash::poseidon2_permutation as poseidon;

global T: comptime u32 = 4;
pub global MERKLE_DEPTH: comptime u32 = 8;

// --- local helpers (mirror circuit) ---
fn hash2(a: Field, b: Field) -> Field {
    poseidon([a, b, 0, 0], T)[0]
}

fn hash4(a: Field, b: Field, c: Field, d: Field) -> Field {
    poseidon([a, b, c, d], T)[0]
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
fn happy_withdraw_min() {
    let asset = 5 as Field;
    let scope = 9 as Field;

    let val: u64 = 10;
    let vk   = 42 as Field;
    let salt = 7 as Field;

    // Build a single-leaf note and toy root
    let C = commit_note(asset, val as Field, vk, salt);
    let mut path: [Field; MERKLE_DEPTH] = [0; MERKLE_DEPTH];
    
    // Calculate root using compute_root
    let root = compute_root(C, 0u32, path);

    // Owner secret and nullifier
    let sk = 99 as Field;
    let nf = derive_nullifier(sk, salt, scope, asset);

    // Public recipient tag + optional amount reveal
    let recip = 1234 as Field;
    let amount_public = val;
    
    std::println("=== VALORES DEL TEST WITHDRAW ===");
    std::println("C (commitment):");
    std::println(C);
    std::println("nf (nullifier):");
    std::println(nf);
    std::println("root:");
    std::println(root);
    std::println("=== FIN VALORES ===");

    super::main(
        // publics
        root, asset, nf, recip, amount_public, scope,
        // priv input note
        super::InNoteOpen {
            commitment: C, value: val, vk, salt, owner_sk: sk, path, index: 0u32
        }
    );
}

// Negative sanity: wrong nullifier should fail (uncomment to see failure).
// #[test]
// fn fails_on_wrong_nullifier() {
//     let asset = 5 as Field;
//     let scope = 9 as Field;
//     let val: u64 = 10; let vk = 42 as Field; let salt = 7 as Field;
//     let C = commit_note(asset, val, vk, salt);
//     let root = hash2(C, 0);
//     let mut path: [Field; MERKLE_DEPTH] = [0; MERKLE_DEPTH];
//     // wrong secret key → wrong nullifier
//     let sk_bad = 123 as Field;
//     let nf_bad = derive_nullifier(sk_bad, salt, scope, asset);
//     super::main(root, asset, nf_bad, 1234 as Field, val as Field, scope,
//         super::InNoteOpen { commitment: C, value: val, vk, salt, owner_sk: 99 as Field, path, index: 0u32 });
// }
