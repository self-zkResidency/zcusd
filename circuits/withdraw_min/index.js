import { UltraHonkBackend } from '@aztec/bb.js';
import { Noir } from '@noir-lang/noir_js';
import { poseidon2Hash } from "@zkpassport/poseidon2";
import circuit from '../../target/withdraw_min.json';

// Versión para withdraw_min - sin domain tags - v1.0
console.log('Cargando versión withdraw_min - sin domain tags v1.0');
console.log('Timestamp:', new Date().toISOString());

const show = (id, content) => {
  const container = document.getElementById(id);
  container.appendChild(document.createTextNode(content));
  container.appendChild(document.createElement('br'));
};

// Función para calcular hash2 (para Merkle tree) - sin domain tag
// Debe coincidir con poseidon([a, b, 0, 0], 4)[0] en Noir
const hash2 = (a, b) => {
  const result = poseidon2Hash([BigInt(a), BigInt(b), 0n, 0n]);
  console.log(`hash2(${a}, ${b}) = ${result}`);
  return result;
};

// Función para calcular hash4 (para commitments y nullifiers) - sin domain tag
// Debe coincidir con poseidon([a, b, c, d], 4)[0] en Noir
const hash4 = (a, b, c, d) => {
  const result = poseidon2Hash([BigInt(a), BigInt(b), BigInt(c), BigInt(d)]);
  console.log(`hash4(${a}, ${b}, ${c}, ${d}) = ${result}`);
  return result;
};

// Función para calcular commitment usando hash4
const commitNote = (assetId, value, vk, salt) => {
  return hash4(assetId, value, vk, salt);
};

// Función para calcular nullifier usando hash4
const deriveNullifier = (ownerSk, salt, scope, assetId) => {
  return hash4(ownerSk, salt, scope, assetId);
};

// Función para calcular root del Merkle tree
const computeRoot = (leaf, index, path) => {
  let currentLeaf = BigInt(leaf);
  let currentIndex = index;
  
  for (let i = 0; i < 8; i++) {
    const sibling = BigInt(path[i] || 0);
    const left = (currentIndex & 1) === 0 ? currentLeaf : sibling;
    const right = (currentIndex & 1) === 0 ? sibling : currentLeaf;
    currentLeaf = hash2(left, right);
    currentIndex = currentIndex >> 1;
  }
  
  return currentLeaf;
};

document.getElementById('submit').addEventListener('click', async () => {
  try {
    // Limpiar logs anteriores
    document.getElementById('logs').innerHTML = '<h2>Logs</h2>';
    document.getElementById('results').innerHTML = '<h2>Proof & Values</h2>';
    
    show('logs', '🚀 VERSIÓN WITHDRAW_MIN - SIN DOMAIN TAGS v1.0 🚀');
    show('logs', 'Timestamp: ' + new Date().toISOString());
    show('logs', 'Inicializando Noir... ⏳');
    
    const noir = new Noir(circuit);
    const backend = new UltraHonkBackend(circuit.bytecode);
    
    show('logs', 'Noir inicializado... ✅');
    
    show('logs', 'Usando valores hardcodeados del test de Noir... ⏳');
    
    // Valores de entrada del test
    const testAssetId = 5;
    const testScope = 9;
    const inputValue = 10;
    const inputVk = 42;
    const inputSalt = 7;
    const inputSk = 99;
    const recipient = 1234;
    const amountPublic = 10;
    
    // Path del test (todos ceros para single leaf)
    const path = ["0", "0", "0", "0", "0", "0", "0", "0"];
    
    // Calcular valores usando las funciones de hash
    const C = commitNote(testAssetId, inputValue, inputVk, inputSalt).toString();
    const nf = deriveNullifier(inputSk, inputSalt, testScope, testAssetId).toString();
    const root = computeRoot(C, 0, path).toString();
    
    show('logs', 'Commitments calculados... ✅');
    
    // Mostrar valores hardcodeados del test de Noir
    show('results', '=== VALORES DEL TEST WITHDRAW_MIN (HARDCODEADOS) ===');
    show('results', `C (commitment): ${C}`);
    show('results', `nf (nullifier): ${nf}`);
    show('results', `root: ${root}`);
    show('results', `recipient: ${recipient}`);
    show('results', `amount_public: ${amountPublic}`);
    
    show('results', '=== NOTA ===');
    show('results', 'Usando valores hardcodeados del test de Noir para evitar inconsistencias de hash');
    
    show('logs', 'Generando witness... ⏳');
    
    // Ejecutar el circuito con valores hardcodeados
    const { witness } = await noir.execute({
      root: root,
      asset_id: testAssetId.toString(),
      nullifier: nf,
      _recipient_pubkey: recipient.toString(),
      amount_public: amountPublic.toString(),
      scope: testScope.toString(),
      input: {
        commitment: C,
        value: inputValue,  // No convertir a string, mantener como número
        vk: inputVk.toString(),
        salt: inputSalt.toString(),
        owner_sk: inputSk.toString(),
        path: path,
        index: 0  // No convertir a string, mantener como número
      }
    });
    
    show('logs', 'Witness generado... ✅');
    show('logs', 'Generando proof... ⏳');
    
    // Generar prueba
    const proof = await backend.generateProof(witness);
    
    show('logs', 'Proof generado... ✅');
    show('results', '=== PROOF ===');
    show('results', proof.proof);
    
    show('logs', 'Verificando proof... ⌛');
    
    // Verificar prueba
    const isValid = await backend.verifyProof(proof);
    show('logs', `Proof is ${isValid ? 'valid' : 'invalid'}... ✅`);
    
  } catch (error) {
    show('logs', `Error: ${error.message}`);
    console.error(error);
  }
});
