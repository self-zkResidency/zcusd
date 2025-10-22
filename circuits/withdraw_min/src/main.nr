use std::hash::poseidon2_permutation as poseidon;

pub global MERKLE_DEPTH: u32 = 8;

fn hash2(a: Field, b: Field) -> Field {
    poseidon([a, b, 0, 0], 4)[0]
}

fn hash4(a: Field, b: Field, c: Field, d: Field) -> Field {
    poseidon([a, b, c, d], 4)[0]
}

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


fn derive_nullifier(owner_sk: Field, salt: Field, scope: Field, asset_id: Field) -> Field {
    hash4(owner_sk, salt, scope, asset_id)
}

// --------- I/O types ---------
struct InNoteOpen {
    commitment: Field,
    value: u64,
    vk: Field,
    salt: Field,
    owner_sk: Field,
    path: [Field; MERKLE_DEPTH],
    index: u32,
}

// --------- Main circuit ---------
fn main(
    // Publics (ABI order - keep stable)
    root:             pub Field,
    asset_id:         pub Field,
    nullifier:        pub Field,
    _recipient_pubkey: pub Field,
    amount_public:    pub Field, // set to 0 for non-revealing mode
    scope:            pub Field,

    // Privates
    input: InNoteOpen
) {
    // 1) Merkle inclusion
    let rr = compute_root(input.commitment, input.index, input.path);
    assert(rr == root);

    // 2) Nullifier
    let nf = derive_nullifier(input.owner_sk, input.salt, scope, asset_id);
    assert(nf == nullifier);

    // 3) Optional amount reveal
    if amount_public != 0 {
        assert((amount_public as u64) == input.value);
    }

    // recipient_pubkey is a public tag; no extra constraint here
}

#[test]
fn happy_withdraw_min() {
    let asset = 5 as Field;
    let scope = 9 as Field;

    let val: u64 = 10;
    let vk   = 42 as Field;
    let salt = 7 as Field;

    // Build a single-leaf note and toy root
    let C = hash4(asset, val as Field, vk, salt);
    let mut path: [Field; MERKLE_DEPTH] = [0; MERKLE_DEPTH];
    
    // Calculate root using compute_root
    let root = compute_root(C, 0u32, path);

    // Owner secret and nullifier
    let sk = 99 as Field;
    let nf = hash4(sk, salt, scope, asset);

    // Public recipient tag + optional amount reveal
    let recip = 1234 as Field;
    let amount_public = val as Field;

    main(
        // publics
        root, asset, nf, recip, amount_public, scope,
        // priv input note
        InNoteOpen {
            commitment: C, value: val, vk, salt, owner_sk: sk, path, index: 0u32
        }
    );
}
