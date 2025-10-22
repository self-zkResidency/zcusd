import { defineConfig } from 'vite';

export default defineConfig({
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
    },
    resolve: {
      // Let Vite handle PnP resolution automatically
      dedupe: ['@aztec/bb.js', '@noir-lang/noir_js', '@zkpassport/poseidon2']
    },
    define: {
      // Ensure proper module resolution
      global: 'globalThis'
    }
  });
  
  