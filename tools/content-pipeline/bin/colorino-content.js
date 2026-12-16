#!/usr/bin/env node
// Thin launcher so `npx colorino-content` works without a build step.
import { register } from 'tsx/esm/api';

register();
await import('../src/cli.ts');
