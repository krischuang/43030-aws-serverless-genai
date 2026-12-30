#!/usr/bin/env node
/**
 * Bundles both Lambda handlers for the Terraform configuration, with the
 * same esbuild options the CDK stack's NodejsFunction applies automatically
 * (see createFunction() in lib/serverless-genai-stack.ts): minified,
 * source-mapped, CommonJS, targeting the Node.js 22 runtime, with every
 * dependency bundled in rather than left external.
 *
 * Terraform has no built-in equivalent of NodejsFunction, so this script
 * runs as an explicit pre-step before `terraform plan` or `terraform
 * apply`. See terraform/README.md.
 */

import { build } from 'esbuild';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const rootDir = path.dirname(path.dirname(fileURLToPath(import.meta.url)));

const handlers = [
  { name: 'generate', entry: 'src/handlers/generate.ts' },
  { name: 'get-request', entry: 'src/handlers/get-request.ts' },
];

for (const handler of handlers) {
  await build({
    entryPoints: [path.join(rootDir, handler.entry)],
    outfile: path.join(rootDir, 'terraform', 'dist', handler.name, 'index.js'),
    bundle: true,
    minify: true,
    sourcemap: true,
    platform: 'node',
    target: 'node22',
    format: 'cjs',
  });
  console.log(`built terraform/dist/${handler.name}/index.js`);
}
