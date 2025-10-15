use std::hash::poseidon2_permutation as poseidon;

fn main() {
    // Example inputs
    let a: Field = 10;
    let b: Field = 32;

    // Sanity math test
    assert(a + b == 42);

    let result_hash: Field = poseidon([a, b, 0, 0], 4)[0];
    let expected_hash: Field = poseidon([10, 32, 0, 0], 4)[0];

    assert(result_hash == expected_hash);
}

#[test]
fn test_main() {
    main();

    // Uncomment to make test fail
    // main(1, 1);
}
