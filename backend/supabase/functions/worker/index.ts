// Entry point on Supabase. All the logic is in handler.mjs, which Node tests (tests/tools/api_test.mjs).
import { createWorker } from './handler.mjs';

Deno.serve(createWorker({ env: Deno.env.toObject() }));
