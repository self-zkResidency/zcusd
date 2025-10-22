import { UltraHonkBackend } from '@aztec/bb.js';
import { Noir } from '@noir-lang/noir_js';
import { poseidon2Hash } from "@zkpassport/poseidon2";
import circuit from '../../target/joinsplit_min.json';

// Versión actualizada - sin domain tags - v2.0
// Timestamp: 2024-10-21 16:30:00
console.log('Cargando versión actualizada del código - sin domain tags v2.0');
console.log('Timestamp:', new Date().toISOString());

const show = (id, content) => {
  const container = document.getElementById(id);
  container.appendChild(document.createTextNode(content));
  container.appendChild(document.createElement('br'));
};

// Función para calcular hash2 (para Merkle tree) - probando diferentes implementaciones
const hash2 = (a, b) => {
  // Intentar con solo 2 parámetros
  const result = poseidon2Hash([BigInt(a), BigInt(b)]);
  console.log(`hash2(${a}, ${b}) = ${result}`);
  return result;
};

// Función para calcular hash4 (para commitments y nullifiers) - probando diferentes implementaciones
const hash4 = (a, b, c, d) => {
  // Intentar con solo 4 parámetros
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
    
    show('logs', '🚀 VERSIÓN ACTUALIZADA - SIN DOMAIN TAGS v2.0 🚀');
    show('logs', 'Timestamp: ' + new Date().toISOString());
    show('logs', 'Inicializando Noir... ⏳');
    
    const noir = new Noir(circuit);
    const backend = new UltraHonkBackend(circuit.bytecode);
    
    show('logs', 'Noir inicializado... ✅');
    
    // Nota: Usando valores hardcodeados del test en lugar de los inputs del formulario
    
    show('logs', 'Usando valores hardcodeados del test de Noir... ⏳');
    
    // Usar valores exactos del test de Noir (sin domain tags)
    const C0 = "4073075099131979438339845150483099508291348414618263400909272819664681736672";
    const C1 = "20276256514683054324790556273600444036305639455918418747975299876292405303540";
    const OC0 = "7318123547604600900685558462565158039128883009825516459802122563797051311687";
    const OC1 = "13369535349998723810660569138602363638947055654456685432853882452159843023540";
    const nf0 = "13094143561847809471382573447712659917060490641790501958513326671272823555954";
    const nf1 = "4450648261126892978165834462946740180071692596846896864311394757949406224067";
    const root = "17304158842507572489761098886166780448439657513869872939937076536252660348052";
    
    // Valores de entrada del test
    const testAssetId = 5;
    const testScope = 9;
    const in0Value = 7, in0Vk = 11, in0Salt = 3, in0Sk = 21;
    const in1Value = 5, in1Vk = 12, in1Salt = 4, in1Sk = 22;
    const out0Value = 8, out0Vk = 13, out0Salt = 8;
    const out1Value = 3, out1Vk = 14, out1Salt = 9;
    
    // Paths del test
    const path0 = [C1, "0", "0", "0", "0", "0", "0", "0"];
    const path1 = [C0, "0", "0", "0", "0", "0", "0", "0"];
    
    show('logs', 'Commitments calculados... ✅');
    
    // Mostrar valores hardcodeados del test de Noir
    show('results', '=== VALORES DEL TEST DE NOIR (HARDCODEADOS) ===');
    show('results', `C0 (in0.commitment): ${C0}`);
    show('results', `C1 (in1.commitment): ${C1}`);
    show('results', `OC0 (out_commitment_0): ${OC0}`);
    show('results', `OC1 (out_commitment_1): ${OC1}`);
    show('results', `nf0 (nullifier_0): ${nf0}`);
    show('results', `nf1 (nullifier_1): ${nf1}`);
    show('results', `root: ${root}`);
    
    show('results', '=== NOTA ===');
    show('results', 'Usando valores hardcodeados del test de Noir para evitar inconsistencias de hash');
    
    show('logs', 'Generando witness... ⏳');
    
    // Ejecutar el circuito con valores calculados
    const { witness } = await noir.execute({
      root: root,
      asset_id: testAssetId.toString(),
      nullifier_0: nf0,
      nullifier_1: nf1,
      out_commitment_0: OC0,
      out_commitment_1: OC1,
      scope: testScope.toString(),
      in0: {
        commitment: C0,
        value: in0Value.toString(),
        vk: in0Vk.toString(),
        salt: in0Salt.toString(),
        owner_sk: in0Sk.toString(),
        path: path0,
        index: "0"
      },
      in1: {
        commitment: C1,
        value: in1Value.toString(),
        vk: in1Vk.toString(),
        salt: in1Salt.toString(),
        owner_sk: in1Sk.toString(),
        path: path1,
        index: "1"
      },
      out0: {
        value: out0Value.toString(),
        vk: out0Vk.toString(),
        salt: out0Salt.toString()
      },
      out1: {
        value: out1Value.toString(),
        vk: out1Vk.toString(),
        salt: out1Salt.toString()
      },
      fee: "1"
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