// Does the waiting jobs (see the jobs table). Started on a timer; only with the worker's own secret.
import { ApiError, errorResponse, json, sameText } from '../_shared/http.mjs';
import { client } from '../_shared/supabase.mjs';

export const createWorker = ({ env, fetch: fetchFn = fetch, budgetMs = 25000, now = Date.now }) => async req => {
  try {
    if (req.method !== 'POST') throw new ApiError('not_found', 'POST only.');
    const secret = String(env.WORKER_SECRET || '');
    if (secret.length < 16) throw new ApiError('not_enabled', 'Set the WORKER_SECRET secret (16 characters or more).');
    if (!sameText(req.headers.get('x-worker-secret') || '', secret)) throw new ApiError('unauthenticated', 'Not allowed.');
    const db = client(env, fetchFn);
    if (!db.ready) throw new ApiError('not_enabled', 'The worker has no database settings.');
    const name = 'edge-' + crypto.randomUUID().slice(0, 8);
    const started = now(), tally = {};
    // one job at a time, so a job claimed is a job started: none waits behind a slow one while its lease runs out
    while (now() - started < budgetMs) {
      const [job] = (await db.rpc('claim_jobs', { p_worker: name, p_n: 1, p_lease_seconds: 120 })) || [];
      if (!job) break;
      // a job that cannot be run stays claimed until its lease ends, then is tried again
      let outcome = 'error';
      try { outcome = await db.rpc('run_job', { p_id: job.id, p_worker: name }); } catch { /* counted below */ }
      tally[outcome] = (tally[outcome] || 0) + 1;
    }
    await db.rpc('api_cleanup', {});
    return json({ jobs: tally });
  } catch (e) {
    return errorResponse(e);
  }
};
