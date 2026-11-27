import { defineConfig } from 'rolldown';

export default defineConfig({
  input: 'src/charts.ts',
  // Given explicitly so Rolldown does not search parent directories, which the Xcode script sandbox denies.
  tsconfig: 'tsconfig.json',
  output: {
    file: 'dist/charts.js',
    format: 'iife',
    name: 'Charts',
  },
});
