import tseslint from "typescript-eslint";
export default [
  { ignores: ["**/.next/**", "**/generated/**", "**/next-env.d.ts"] },
  ...tseslint.configs.recommended,
];
