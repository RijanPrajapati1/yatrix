import 'server-only';

export const IS_PROD = process.env.NODE_ENV === 'production';

const LOCAL_API_URL = 'http://localhost:4000/api/v1';
const PRODUCTION_API_URL = 'https://yatrix-api.onrender.com/api/v1';

/**
 * Base URL of the Yatrix API, without a trailing slash. Server-side only.
 * `next dev` talks to a local server and `next build` / `next start` to the
 * deployed one. `API_URL` overrides both.
 */
export const API_URL = (process.env.API_URL || (IS_PROD ? PRODUCTION_API_URL : LOCAL_API_URL)).replace(/\/+$/, '');

/** Optional public origin of the dashboard, used for the CSRF Origin check. */
export const APP_ORIGIN = process.env.APP_ORIGIN?.replace(/\/+$/, '') || null;

/** Timeout for calls to the API. */
export const API_TIMEOUT_MS = 15_000;


//npm run dev
//npm run build