export default {
  optimizeDeps: {
    esbuildOptions: { target: 'esnext' },
    exclude: [
      '@noir-lang/noirc_abi', 
      '@noir-lang/acvm_js',
      '@aztec/bb.js',
      '@noir-lang/noir_js',
      '@zkpassport/poseidon2'
    ],
    include: []
  },
  root: '.',
  server: {
    port: 5173,
    open: true,
    fs: {
      allow: ['..']
    }
  },
  build: {
    target: 'esnext',
    rollupOptions: {
      external: ['@noir-lang/noirc_abi', '@noir-lang/acvm_js']
    }
  }
};

