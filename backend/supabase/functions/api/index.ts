// Entry point on Supabase. All the logic is in handler.mjs, which Node tests (tests/tools/api_test.mjs).
import { createApi } from './handler.mjs';

Deno.serve(createApi({ env: Deno.env.toObject() }));
