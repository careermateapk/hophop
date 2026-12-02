import { handle } from './app';
import type { Env } from './util';

export default {
  fetch(req: Request, env: Env, ctx: ExecutionContext) {
    return handle(req, env, ctx);
  },
};
